"""Installed package database, transactional install/upgrade/remove, and verification."""

from __future__ import annotations

import fcntl
import os
import shutil
from contextlib import contextmanager
from pathlib import Path
from typing import Iterator

from .archive import extract_payload, inspect_package, sha256_file
from .models import (
    DependencyError,
    FileEntry,
    PackageConflictError,
    PkgInfo,
    VerificationError,
)
from .triggers import run_triggers

PROTECTED_DIRS = frozenset(
    {
        "bin",
        "boot",
        "dev",
        "etc",
        "home",
        "lib",
        "lib32",
        "lib64",
        "mnt",
        "opt",
        "proc",
        "root",
        "run",
        "sbin",
        "srv",
        "sys",
        "tmp",
        "usr",
        "usr/bin",
        "usr/include",
        "usr/lib",
        "usr/lib32",
        "usr/libexec",
        "usr/sbin",
        "usr/share",
        "var",
        "var/db",
        "var/db/cruor",
        "var/db/cruor/installed",
        "var/lib",
        "var/log",
        "var/service",
        "var/tmp",
    }
)


USRMERGE_SYMLINK_DIRS = frozenset({"bin", "sbin", "lib", "lib32", "lib64", "usr/lib64", "usr/sbin"})


def world_file_path(root: Path) -> Path:
    return root / "etc" / "cruor-world"


def read_world(root: Path) -> list[str]:
    wf = world_file_path(root)
    if not wf.is_file():
        return []
    names: list[str] = []
    seen: set[str] = set()
    for line in wf.read_text(encoding="utf-8", errors="ignore").splitlines():
        name = line.split("#", 1)[0].strip()
        if name and name not in seen:
            seen.add(name)
            names.append(name)
    return names


def write_world(root: Path, names: list[str]) -> Path:
    wf = world_file_path(root)
    wf.parent.mkdir(parents=True, exist_ok=True)
    clean = sorted({n.strip() for n in names if n.strip()})
    body = "# Explicit packages for CruorLinux (used by cruor-pkg autoremove/apply)\n"
    if clean:
        body += "\n".join(clean) + "\n"
    wf.write_text(body, encoding="utf-8")
    return wf


def add_to_world(root: Path, names: list[str]) -> list[str]:
    cur = read_world(root)
    merged = sorted(set(cur) | {n.strip() for n in names if n.strip()})
    write_world(root, merged)
    return merged


def remove_from_world(root: Path, names: list[str]) -> list[str]:
    cur = read_world(root)
    drop = {n.strip() for n in names}
    updated = [n for n in cur if n not in drop]
    if cur or world_file_path(root).is_file():
        write_world(root, updated)
    return updated


class CruorDB:
    """Manages installed packages under <root>/var/db/cruor/installed."""

    def __init__(self, root: Path) -> None:
        self.root = root.resolve()
        self.db_root = self.root / "var" / "db" / "cruor"
        self.installed_dir = self.db_root / "installed"
        self.lock_file = self.db_root / "lock"

    def ensure_layout(self) -> None:
        self.installed_dir.mkdir(parents=True, exist_ok=True)

    @contextmanager
    def locked(self) -> Iterator[None]:
        self.ensure_layout()
        with self.lock_file.open("a+") as lf:
            fcntl.flock(lf.fileno(), fcntl.LOCK_EX)
            try:
                yield
            finally:
                fcntl.flock(lf.fileno(), fcntl.LOCK_UN)

    def list_installed(self) -> dict[str, PkgInfo]:
        if not self.installed_dir.is_dir():
            return {}
        result: dict[str, PkgInfo] = {}
        for entry in sorted(self.installed_dir.iterdir()):
            pkginfo_path = entry / "PKGINFO"
            if entry.is_dir() and pkginfo_path.is_file():
                info = PkgInfo.from_pkginfo_text(pkginfo_path.read_text(encoding="utf-8"))
                result[info.name] = info
        return result

    def get_files(self, pkgname: str) -> list[FileEntry]:
        files_path = self.installed_dir / pkgname / "FILES"
        if not files_path.is_file():
            raise VerificationError(f"Package {pkgname!r} is not installed")
        return [
            FileEntry.from_line(line)
            for line in files_path.read_text(encoding="utf-8").splitlines()
            if line.strip()
        ]

    def _safe_target(self, relpath: str) -> Path:
        norm = Path(os.path.normpath(str(self.root / relpath)))
        if norm != self.root and self.root not in norm.parents:
            raise VerificationError(f"Target escapes root {self.root}: {relpath}")
        return norm

    def _other_owned_paths(self, exclude_pkg: str) -> tuple[set[str], set[str]]:
        """Return (non_dir_paths, dir_paths) owned by packages other than exclude_pkg."""
        non_dirs: set[str] = set()
        dirs: set[str] = set()
        for name in self.list_installed():
            if name == exclude_pkg:
                continue
            for entry in self.get_files(name):
                if entry.ftype == "d":
                    dirs.add(entry.relpath)
                else:
                    non_dirs.add(entry.relpath)
        return non_dirs, dirs

    def _prune_removed_entries(
        self,
        removed_non_dirs: list[FileEntry],
        candidate_dirs: list[FileEntry],
        other_non_dirs: set[str],
        other_dirs: set[str],
    ) -> None:
        for entry in removed_non_dirs:
            if entry.relpath in other_non_dirs:
                continue
            target = self._safe_target(entry.relpath)
            if target.is_symlink() or target.is_file():
                target.unlink()

        # Remove deepest directories first if empty and not shared
        for entry in sorted(candidate_dirs, key=lambda e: len(e.relpath.split("/")), reverse=True):
            if entry.relpath in PROTECTED_DIRS or entry.relpath in other_dirs:
                continue
            target = self._safe_target(entry.relpath)
            if target.is_dir() and not target.is_symlink():
                try:
                    target.rmdir()
                except OSError:
                    pass

    def install_archive(
        self,
        archive_path: Path,
        *,
        force: bool = False,
        check_deps: bool = True,
        run_triggers_now: bool = True,
    ) -> PkgInfo:
        """Install or upgrade a .cruor.tar.zst archive into self.root."""
        pkg = inspect_package(archive_path)
        info = pkg.pkginfo

        with self.locked():
            installed = self.list_installed()
            provided_by_installed = {
                prov: name
                for name, inst_info in installed.items()
                for prov in [name, *inst_info.provides]
            }

            # Check conflicts declared by new package and by existing packages
            for conflict in info.conflicts:
                owner = provided_by_installed.get(conflict)
                if owner and owner != info.name and not force:
                    raise PackageConflictError(
                        f"{info.name} conflicts with installed package {owner} ({conflict})"
                    )
            for inst_name, inst_info in installed.items():
                if inst_name == info.name:
                    continue
                new_provides = {info.name, *info.provides}
                hit = new_provides.intersection(inst_info.conflicts)
                if hit and not force:
                    raise PackageConflictError(
                        f"Installed package {inst_name} conflicts with {info.name} ({', '.join(sorted(hit))})"
                    )

            if check_deps:
                missing = [dep for dep in info.depends if dep not in provided_by_installed]
                if missing:
                    raise DependencyError(
                        f"Missing dependencies for {info.name}: {', '.join(missing)}"
                    )

            other_non_dirs, other_dirs = self._other_owned_paths(exclude_pkg=info.name)
            if not force:
                collisions = [
                    e.relpath
                    for e in pkg.files
                    if e.ftype != "d" and e.relpath in other_non_dirs
                ]
                if collisions:
                    sample = ", ".join(collisions[:5])
                    raise PackageConflictError(
                        f"File conflict installing {info.name}: {sample}"
                    )

            old_files: list[FileEntry] = []
            if info.name in installed:
                old_files = self.get_files(info.name)

            extract_payload(archive_path, self.root)

            # Remove obsolete files from previous version during upgrade
            if old_files:
                new_paths = {e.relpath for e in pkg.files}
                obsolete_non_dirs = [
                    e for e in old_files if e.ftype != "d" and e.relpath not in new_paths
                ]
                obsolete_dirs = [
                    e for e in old_files if e.ftype == "d" and e.relpath not in new_paths
                ]
                self._prune_removed_entries(
                    obsolete_non_dirs, obsolete_dirs, other_non_dirs, other_dirs
                )

            pkg_db_dir = self.installed_dir / info.name
            pkg_db_dir.mkdir(parents=True, exist_ok=True)
            (pkg_db_dir / "PKGINFO").write_text(info.to_pkginfo_text(), encoding="utf-8")
            (pkg_db_dir / "FILES").write_text(
                "".join(e.to_line() + "\n" for e in pkg.files),
                encoding="utf-8",
            )
            install_file = pkg_db_dir / "INSTALL"
            if pkg.install_script is not None:
                install_file.write_text(pkg.install_script, encoding="utf-8")
            elif install_file.exists():
                install_file.unlink()

            if run_triggers_now and info.triggers:
                run_triggers(set(info.triggers), self.root)

        return info

    def remove_package(
        self,
        name: str,
        *,
        force: bool = False,
        run_triggers_now: bool = True,
    ) -> PkgInfo:
        """Uninstall a package by name, preserving shared files and checking reverse deps."""
        with self.locked():
            installed = self.list_installed()
            if name not in installed:
                raise VerificationError(f"Package {name!r} is not installed")
            info = installed[name]

            if not force:
                # Check if any other installed package needs name (or unique provides)
                other_provides: set[str] = set()
                for other_name, other_info in installed.items():
                    if other_name != name:
                        other_provides.add(other_name)
                        other_provides.update(other_info.provides)

                needed_tokens = ({name, *info.provides}) - other_provides
                dependents = [
                    other_name
                    for other_name, other_info in installed.items()
                    if other_name != name and needed_tokens.intersection(other_info.depends)
                ]
                if dependents:
                    raise DependencyError(
                        f"Cannot remove {name}; required by: {', '.join(sorted(dependents))}"
                    )

            old_files = self.get_files(name)
            other_non_dirs, other_dirs = self._other_owned_paths(exclude_pkg=name)
            self._prune_removed_entries(
                [e for e in old_files if e.ftype != "d"],
                [e for e in old_files if e.ftype == "d"],
                other_non_dirs,
                other_dirs,
            )

            shutil.rmtree(self.installed_dir / name)

            if run_triggers_now and info.triggers:
                run_triggers(set(info.triggers), self.root)

        return info

    def find_orphans(self, world_names: list[str]) -> list[str]:
        """Return installed package names not reachable from world_names."""
        installed = self.list_installed()
        if not world_names:
            return []
        provided_map: dict[str, list[str]] = {}
        for name, info in installed.items():
            for token in (name, *info.provides):
                provided_map.setdefault(token, []).append(name)

        keep: set[str] = set()
        stack: list[str] = [n for n in world_names if n in installed]
        while stack:
            cur = stack.pop()
            if cur in keep or cur not in installed:
                continue
            keep.add(cur)
            for dep in installed[cur].depends:
                for owner in provided_map.get(dep, ()):
                    if owner not in keep:
                        stack.append(owner)
        return sorted(set(installed) - keep)

    def autoremove_orphans(self, world_names: list[str], *, dry_run: bool = False) -> list[PkgInfo]:
        """Remove installed packages not reachable from world_names."""
        orphans = self.find_orphans(world_names)
        if not orphans or dry_run:
            return [self.list_installed()[n] for n in orphans] if dry_run else []

        removed: list[PkgInfo] = []
        triggers_to_run: set[str] = set()
        for name in orphans:
            installed = self.list_installed()
            if name not in installed:
                continue
            info = self.remove_package(name, force=True, run_triggers_now=False)
            removed.append(info)
            triggers_to_run.update(info.triggers)
        if triggers_to_run:
            run_triggers(triggers_to_run, self.root)
        return removed

    def verify_package(self, name: str | None = None) -> list[str]:
        """Verify installed files match recorded types, symlinks, and SHA-256 digests."""
        installed = self.list_installed()
        targets = [name] if name else sorted(installed)
        issues: list[str] = []

        for pkg_name in targets:
            if pkg_name not in installed:
                issues.append(f"{pkg_name}: package not installed")
                continue
            for entry in self.get_files(pkg_name):
                path = self._safe_target(entry.relpath)
                if entry.ftype == "d":
                    is_usrmerge = entry.relpath in USRMERGE_SYMLINK_DIRS and path.is_symlink() and path.is_dir()
                    if not path.is_dir() or (path.is_symlink() and not is_usrmerge):
                        issues.append(f"{pkg_name}: missing directory /{entry.relpath}")
                elif entry.ftype == "l":
                    if not path.is_symlink():
                        issues.append(f"{pkg_name}: missing symlink /{entry.relpath}")
                    elif os.readlink(path) != entry.link_target:
                        issues.append(
                            f"{pkg_name}: symlink mismatch /{entry.relpath} "
                            f"({os.readlink(path)!r} != {entry.link_target!r})"
                        )
                elif entry.ftype == "f":
                    if not path.is_file() or path.is_symlink():
                        issues.append(f"{pkg_name}: missing file /{entry.relpath}")
                    elif sha256_file(path) != entry.sha256:
                        issues.append(f"{pkg_name}: SHA-256 mismatch /{entry.relpath}")

        return issues
