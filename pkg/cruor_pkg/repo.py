"""Local and HTTP binary repository indexing and dependency-resolved installation."""

from __future__ import annotations

import json
import shutil
import tempfile
import urllib.error
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

from .archive import inspect_package, sha256_file
from .db import CruorDB
from .models import PkgInfo, VerificationError
from .repack import is_newer_version
from .resolver import resolve_install_order
from .triggers import run_triggers

INDEX_FILENAME = "INDEX.json"


def is_remote_repo(repo_source: str | Path) -> bool:
    """Return True if repo_source is an HTTP/HTTPS URL."""
    return isinstance(repo_source, str) and repo_source.startswith(("http://", "https://"))


def _fetch_url_bytes(url: str) -> bytes:
    try:
        with urllib.request.urlopen(url, timeout=60) as resp:
            return resp.read()
    except (urllib.error.URLError, urllib.error.HTTPError, OSError) as exc:
        raise VerificationError(f"Failed to fetch {url}: {exc}") from exc


def _download_to_file(url: str, dest: Path) -> None:
    try:
        with urllib.request.urlopen(url, timeout=120) as resp, dest.open("wb") as fh:
            shutil.copyfileobj(resp, fh)
    except (urllib.error.URLError, urllib.error.HTTPError, OSError) as exc:
        raise VerificationError(f"Failed to download {url}: {exc}") from exc


def build_index(repo_dir: Path) -> Path:
    """Scan *.cruor.tar.zst files in repo_dir and write INDEX.json."""
    repo_dir.mkdir(parents=True, exist_ok=True)
    packages: dict[str, dict] = {}

    for archive_path in sorted(repo_dir.glob("*.cruor.tar.zst")):
        pkg = inspect_package(archive_path)
        info = pkg.pkginfo
        packages[info.name] = {
            "filename": archive_path.name,
            "archive_size": archive_path.stat().st_size,
            "archive_sha256": sha256_file(archive_path),
            "pkginfo": info.to_dict(),
        }

    index_data = {
        "schema": 1,
        "generated_at": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "packages": packages,
    }
    index_path = repo_dir / INDEX_FILENAME
    index_path.write_text(json.dumps(index_data, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    return index_path


def load_index(repo_source: str | Path) -> dict[str, tuple[PkgInfo, dict]]:
    """Load INDEX.json (local dir or HTTP URL) into package_name -> (PkgInfo, record)."""
    if is_remote_repo(repo_source):
        url = f"{str(repo_source).rstrip('/')}/{INDEX_FILENAME}"
        raw = json.loads(_fetch_url_bytes(url).decode("utf-8"))
    else:
        repo_dir = Path(repo_source)
        index_path = repo_dir / INDEX_FILENAME
        if not index_path.is_file():
            build_index(repo_dir)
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
) -> list[PkgInfo]:
    """Resolve dependencies from local or remote repo, verify SHA-256, and install into root."""
    repo_map = load_index(repo_source)
    available = {name: pair[0] for name, pair in repo_map.items()}
    remote = is_remote_repo(repo_source)

    db = CruorDB(root)
    installed = db.list_installed()
    install_order = resolve_install_order(names, available, installed)

    installed_pkgs: list[PkgInfo] = []
    collected_triggers: set[str] = set()

    cache_parent = root / "var" / "tmp"
    cache_parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="cruor-pkg-dl-", dir=cache_parent) as dl_tmp:
        dl_dir = Path(dl_tmp)
        for pkg_name in install_order:
            info, record = repo_map[pkg_name]
            # Skip non-requested already up-to-date dependencies unless forced
            existing = installed.get(pkg_name)
            if (
                not force
                and pkg_name not in names
                and existing is not None
                and existing.full_version == info.full_version
            ):
                continue

            if remote:
                archive_path = dl_dir / record["filename"]
                url = f"{str(repo_source).rstrip('/')}/{record['filename']}"
                _download_to_file(url, archive_path)
            else:
                archive_path = Path(repo_source) / record["filename"]
                if not archive_path.is_file():
                    raise VerificationError(f"Repository archive missing: {archive_path}")

            actual_sha = sha256_file(archive_path)
            if actual_sha != record["archive_sha256"]:
                raise VerificationError(
                    f"Archive checksum mismatch for {archive_path.name}: "
                    f"{actual_sha} != {record['archive_sha256']}"
                )

            res = db.install_archive(
                archive_path,
                force=force,
                check_deps=True,
                run_triggers_now=False,
            )
            installed_pkgs.append(res)
            collected_triggers.update(res.triggers)
            installed[pkg_name] = res

    if collected_triggers:
        run_triggers(collected_triggers, root.resolve())

    return installed_pkgs


def upgrade_packages(
    names: list[str] | None,
    root: Path,
    repo_source: str | Path,
    *,
    force: bool = False,
) -> list[PkgInfo]:
    """Upgrade installed packages from repo_source when newer versions are indexed."""
    repo_map = load_index(repo_source)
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
    return install_packages(to_upgrade, root, repo_source, force=force)
