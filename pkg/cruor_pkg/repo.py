"""Local binary repository indexing and dependency-resolved installation."""

from __future__ import annotations

import json
from datetime import datetime, timezone
from pathlib import Path

from .archive import inspect_package, sha256_file
from .db import CruorDB
from .models import PkgInfo, VerificationError
from .resolver import resolve_install_order
from .triggers import run_triggers

INDEX_FILENAME = "INDEX.json"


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


def load_index(repo_dir: Path) -> dict[str, tuple[PkgInfo, dict]]:
    """Load INDEX.json into a map of package_name -> (PkgInfo, index_record)."""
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
    repo_dir: Path,
    *,
    force: bool = False,
) -> list[PkgInfo]:
    """Resolve dependencies from repo_dir, verify archive hashes, and install into root."""
    repo_map = load_index(repo_dir)
    available = {name: pair[0] for name, pair in repo_map.items()}

    db = CruorDB(root)
    installed = db.list_installed()
    install_order = resolve_install_order(names, available, installed)

    installed_pkgs: list[PkgInfo] = []
    collected_triggers: set[str] = set()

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

        archive_path = repo_dir / record["filename"]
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
