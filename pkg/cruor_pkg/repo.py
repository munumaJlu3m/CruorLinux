"""Local and HTTP binary repository indexing and dependency-resolved installation."""

from __future__ import annotations

import json
import os
import shutil
import subprocess
import tempfile
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor, as_completed
from datetime import datetime, timezone
from pathlib import Path

from .archive import inspect_package, pick_staging_dir, sha256_file
from .db import CruorDB
from .models import PkgInfo, VerificationError
from .repack import is_newer_version
from .resolver import resolve_install_order
from .triggers import run_triggers

INDEX_FILENAME = "INDEX.json"
INDEX_CACHE_FILENAME = ".index-cache.json"
INDEX_SIG_FILENAME = "INDEX.json.minisig"


def is_remote_repo(repo_source: str | Path) -> bool:
    return isinstance(repo_source, str) and repo_source.startswith(("http://", "https://"))


def _fetch_url_bytes(url: str) -> bytes:
    try:
        with urllib.request.urlopen(url, timeout=60) as resp:
            return resp.read()
    except (urllib.error.URLError, urllib.error.HTTPError, OSError) as exc:
        raise VerificationError(f"Failed to fetch {url}: {exc}") from exc


def _download_to_file(url: str, dest: Path, retries: int = 3) -> None:
    part = dest.with_name(dest.name + ".part")
    last_err: Exception | None = None
    for _ in range(retries):
        existing = part.stat().st_size if part.is_file() else 0
        headers = {"User-Agent": "cruor-pkg/0.3"}
        if existing > 0:
            headers["Range"] = f"bytes={existing}-"
        req = urllib.request.Request(url, headers=headers)
        try:
            with urllib.request.urlopen(req, timeout=180) as resp:
                status = getattr(resp, "status", 200)
                if status == 206 and existing > 0:
                    mode = "ab"
                else:
                    mode = "wb"
                with part.open(mode) as fh:
                    shutil.copyfileobj(resp, fh, length=1024 * 256)
            os.replace(part, dest)
            return
        except urllib.error.HTTPError as exc:
            if exc.code == 416 and existing > 0:
                os.replace(part, dest)
                return
            last_err = exc
        except (urllib.error.URLError, OSError) as exc:
            last_err = exc
    raise VerificationError(f"Failed to download {url}: {last_err}")


def verify_minisign(data_path: Path, sig_path: Path, pubkey: str) -> None:
    minisign = shutil.which("minisign")
    if not minisign:
        raise VerificationError("minisign binary not found, cannot verify repository signature")
    cmd = [minisign, "-Vm", str(data_path), "-x", str(sig_path)]
    if Path(pubkey).is_file():
        cmd.extend(["-p", pubkey])
    else:
        cmd.extend(["-P", pubkey])
    res = subprocess.run(cmd, capture_output=True, text=True, check=False)
    if res.returncode != 0:
        raise VerificationError(f"Repository signature verification failed: {res.stderr.strip() or res.stdout.strip()}")


def build_index(
    repo_dir: Path,
    *,
    use_cache: bool = True,
    sign_key: str | None = None,
) -> Path:
    """Scan *.cruor.tar.zst files in repo_dir and write INDEX.json."""
    repo_dir.mkdir(parents=True, exist_ok=True)
    cache_path = repo_dir / INDEX_CACHE_FILENAME
    prev_cache: dict[str, dict] = {}
    if use_cache and cache_path.is_file():
        try:
            prev_cache = json.loads(cache_path.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError):
            prev_cache = {}

    new_cache: dict[str, dict] = {}
    candidates: dict[str, tuple[PkgInfo, dict]] = {}

    for archive_path in sorted(repo_dir.glob("*.cruor.tar.zst")):
        st = archive_path.stat()
        cached = prev_cache.get(archive_path.name)
        if (
            cached
            and cached.get("size") == st.st_size
            and cached.get("mtime_ns") == st.st_mtime_ns
            and "pkginfo" in cached
            and "archive_sha256" in cached
        ):
            info = PkgInfo.from_dict(cached["pkginfo"])
            record = {
                "filename": archive_path.name,
                "archive_size": st.st_size,
                "archive_sha256": cached["archive_sha256"],
                "pkginfo": cached["pkginfo"],
            }
        else:
            pkg = inspect_package(archive_path)
            info = pkg.pkginfo
            record = {
                "filename": archive_path.name,
                "archive_size": st.st_size,
                "archive_sha256": sha256_file(archive_path),
                "pkginfo": info.to_dict(),
            }

        new_cache[archive_path.name] = {
            "size": st.st_size,
            "mtime_ns": st.st_mtime_ns,
            "archive_sha256": record["archive_sha256"],
            "pkginfo": record["pkginfo"],
        }

        existing = candidates.get(info.name)
        if existing is None or is_newer_version(info.version, info.release, existing[0].version, existing[0].release):
            candidates[info.name] = (info, record)

    packages = {name: pair[1] for name, pair in sorted(candidates.items())}
    index_data = {
        "schema": 1,
        "generated_at": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "packages": packages,
    }
    index_path = repo_dir / INDEX_FILENAME
    tmp_idx = index_path.with_suffix(".tmp")
    tmp_idx.write_text(json.dumps(index_data, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    os.replace(tmp_idx, index_path)

    try:
        tmp_cache = cache_path.with_suffix(".tmp")
        tmp_cache.write_text(json.dumps(new_cache, separators=(",", ":")), encoding="utf-8")
        os.replace(tmp_cache, cache_path)
    except OSError:
        pass

    if sign_key:
        minisign = shutil.which("minisign")
        if not minisign:
            raise VerificationError("minisign binary not found for repository signing")
        sig_path = repo_dir / INDEX_SIG_FILENAME
        res = subprocess.run(
            [minisign, "-Sm", str(index_path), "-s", sign_key, "-x", str(sig_path)],
            check=False,
            capture_output=True,
            text=True,
        )
        if res.returncode != 0:
            raise VerificationError(f"minisign failed: {res.stderr.strip() or res.stdout.strip()}")

    return index_path


def load_index(
    repo_source: str | Path,
    *,
    pubkey: str | None = None,
) -> dict[str, tuple[PkgInfo, dict]]:
    """Load INDEX.json (local dir or HTTP URL) into package_name -> (PkgInfo, record)."""
    if is_remote_repo(repo_source):
        base = str(repo_source).rstrip("/")
        raw_bytes = _fetch_url_bytes(f"{base}/{INDEX_FILENAME}")
        if pubkey:
            with tempfile.TemporaryDirectory(prefix="cruor-sig-") as td:
                idx_tmp = Path(td) / INDEX_FILENAME
                sig_tmp = Path(td) / INDEX_SIG_FILENAME
                idx_tmp.write_bytes(raw_bytes)
                sig_tmp.write_bytes(_fetch_url_bytes(f"{base}/{INDEX_SIG_FILENAME}"))
                verify_minisign(idx_tmp, sig_tmp, pubkey)
        raw = json.loads(raw_bytes.decode("utf-8"))
    else:
        repo_dir = Path(repo_source)
        index_path = repo_dir / INDEX_FILENAME
        if not index_path.is_file():
            build_index(repo_dir)
        if pubkey:
            sig_path = repo_dir / INDEX_SIG_FILENAME
            if not sig_path.is_file():
                raise VerificationError(f"Missing repository signature: {sig_path}")
            verify_minisign(index_path, sig_path, pubkey)
        raw = json.loads(index_path.read_text(encoding="utf-8"))

    out: dict[str, tuple[PkgInfo, dict]] = {}
    for name, record in raw.get("packages", {}).items():
        out[name] = (PkgInfo.from_dict(record["pkginfo"]), record)
    return out


def install_packages(
    names: list[str],
    root: Path,
    repo_source: str | Path,
    *,
    force: bool = False,
    pubkey: str | None = None,
    keep_cache: bool = False,
    on_installed=None,
) -> list[PkgInfo]:
    """Resolve dependencies from local or remote repo, verify SHA-256, and install into root."""
    repo_map = load_index(repo_source, pubkey=pubkey)
    available = {name: pair[0] for name, pair in repo_map.items()}
    remote = is_remote_repo(repo_source)

    db = CruorDB(root)
    installed = db.list_installed()
    install_order = resolve_install_order(names, available, installed)

    requested_resolved: set[str] = set()
    prov_map: dict[str, str] = {}
    for pname, pinfo in available.items():
        prov_map[pname] = pname
        for pv in pinfo.provides:
            prov_map.setdefault(pv, pname)
    for req in names:
        if req in prov_map:
            requested_resolved.add(prov_map[req])

    needed_order: list[str] = []
    for pkg_name in install_order:
        info, _ = repo_map[pkg_name]
        existing = installed.get(pkg_name)
        if (
            not force
            and pkg_name not in requested_resolved
            and existing is not None
            and existing.full_version == info.full_version
        ):
            continue
        needed_order.append(pkg_name)

    if not needed_order:
        return []

    installed_pkgs: list[PkgInfo] = []
    collected_triggers: set[str] = set()
    cache_dir = root / "var" / "cache" / "cruor-pkg"
    stage_parent = pick_staging_dir(root)
    stage_parent.mkdir(parents=True, exist_ok=True)
    if keep_cache:
        cache_dir.mkdir(parents=True, exist_ok=True)

    with tempfile.TemporaryDirectory(prefix="cruor-pkg-dl-", dir=stage_parent) as dl_tmp:
        dl_dir = cache_dir if keep_cache else Path(dl_tmp)
        archive_paths: dict[str, Path] = {}

        if remote:
            base = str(repo_source).rstrip("/")
            to_fetch: list[tuple[str, str, Path, str]] = []
            for pkg_name in needed_order:
                _, record = repo_map[pkg_name]
                dest = dl_dir / record["filename"]
                if keep_cache and dest.is_file() and sha256_file(dest) == record["archive_sha256"]:
                    archive_paths[pkg_name] = dest
                else:
                    to_fetch.append((pkg_name, f"{base}/{record['filename']}", dest, record["archive_sha256"]))
            if to_fetch:
                workers = min(4, len(to_fetch))
                with ThreadPoolExecutor(max_workers=workers) as pool:
                    futures = {pool.submit(_download_to_file, url, dest): (pn, dest, sha) for pn, url, dest, sha in to_fetch}
                    for fut in as_completed(futures):
                        pn, dest, expected_sha = futures[fut]
                        fut.result()
                        actual_sha = sha256_file(dest)
                        if actual_sha != expected_sha:
                            dest.unlink(missing_ok=True)
                            raise VerificationError(
                                f"Archive checksum mismatch for {dest.name}: {actual_sha} != {expected_sha}"
                            )
                        archive_paths[pn] = dest
        else:
            for pkg_name in needed_order:
                _, record = repo_map[pkg_name]
                archive_path = Path(repo_source) / record["filename"]
                if not archive_path.is_file():
                    raise VerificationError(f"Repository archive missing: {archive_path}")
                actual_sha = sha256_file(archive_path)
                if actual_sha != record["archive_sha256"]:
                    raise VerificationError(
                        f"Archive checksum mismatch for {archive_path.name}: "
                        f"{actual_sha} != {record['archive_sha256']}"
                    )
                archive_paths[pkg_name] = archive_path

        for pkg_name in needed_order:
            archive_path = archive_paths[pkg_name]
            cached_name = str(archive_path) if (keep_cache or not remote) else ""
            res = db.install_archive(
                archive_path,
                force=force,
                check_deps=True,
                run_triggers_now=False,
                cached_archive_name=cached_name,
            )
            installed_pkgs.append(res)
            collected_triggers.update(res.triggers)
            installed[pkg_name] = res
            if on_installed is not None:
                on_installed(res, pkg_name in requested_resolved, list(db.last_cruornew))

    if collected_triggers:
        run_triggers(collected_triggers, root.resolve())

    return installed_pkgs


def upgrade_packages(
    names: list[str] | None,
    root: Path,
    repo_source: str | Path,
    *,
    force: bool = False,
    pubkey: str | None = None,
    keep_cache: bool = False,
) -> list[PkgInfo]:
    """Upgrade installed packages from repo_source when newer versions are indexed."""
    repo_map = load_index(repo_source, pubkey=pubkey)
    db = CruorDB(root)
    installed = db.list_installed()

    candidates = list(names) if names else sorted(installed.keys())
    to_upgrade: list[str] = []
    for pkg_name in candidates:
        cur = installed.get(pkg_name)
        if cur is None or pkg_name not in repo_map:
            continue
        cand = repo_map[pkg_name][0]
        if force or is_newer_version(cand.version, cand.release, cur.version, cur.release):
            to_upgrade.append(pkg_name)

    if not to_upgrade:
        return []
    return install_packages(to_upgrade, root, repo_source, force=force, pubkey=pubkey, keep_cache=keep_cache)
