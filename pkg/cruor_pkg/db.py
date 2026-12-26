"""Installed package database, transactional install/upgrade/remove, and verification."""

from __future__ import annotations

import fcntl
import json
import os
import shutil
import stat
import tempfile
from contextlib import contextmanager
from datetime import datetime, timezone
from pathlib import Path
from typing import Iterator

from .archive import extract_payload, inspect_package, sha256_file
from .models import (
    DependencyError,
    FileEntry,
    PackageConflictError,
    PkgInfo,
    VerificationError,
    normalize_usrmerge_path,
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
        "var/cache",
        "var/db",
        "var/db/cruor",
        "var/db/cruor/installed",
        "var/lib",
        "var/log",
        "var/service",
        "var/tmp",
    }
)


USRMERGE_SYMLINK_DIRS = frozenset({"bin", "sbin", "lib", "lib32", "lib64", "usr/lib64", "usr/sbin", "var/run"})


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
        self.history_file = self.db_root / "history.log"
        self.owners_cache_file = self.db_root / "owners.json"
        self.last_cruornew: list[str] = []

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

    def _sbin_merged(self) -> bool:
        usr_sbin = self.root / "usr" / "sbin"
        return usr_sbin.is_symlink() and os.readlink(usr_sbin) in {"bin", "/usr/bin"}

    def _norm_path(self, relpath: str) -> str:
        return normalize_usrmerge_path(relpath, sbin_merged=self._sbin_merged())

    def _installed_stamp(self) -> dict[str, int]:
        if not self.installed_dir.is_dir():
            return {}
        stamp: dict[str, int] = {}
        for entry in sorted(self.installed_dir.iterdir()):
            fp = entry / "FILES"
            if entry.is_dir() and fp.is_file():
                stamp[entry.name] = fp.stat().st_mtime_ns
        return stamp

    def load_owners_map(self, *, refresh: bool = False) -> dict[str, tuple[str, str]]:
        """Return normalized_relpath -> (pkgname, ftype) using an on-disk cache."""
        stamp = self._installed_stamp()
        if not refresh and self.owners_cache_file.is_file():
            try:
                data = json.loads(self.owners_cache_file.read_text(encoding="utf-8"))
                if data.get("stamp") == stamp:
                    return {k: (v[0], v[1]) for k, v in data.get("owners", {}).items()}
            except (OSError, json.JSONDecodeError, KeyError, IndexError, TypeError):
                pass

        owners: dict[str, tuple[str, str]] = {}
        for pkgname in sorted(stamp):
            for entry in self.get_files(pkgname):
                key = self._norm_path(entry.relpath)
                if entry.ftype != "d" or key not in owners:
                    owners[key] = (pkgname, entry.ftype)
        try:
            self.ensure_layout()
            tmp = self.owners_cache_file.with_suffix(".tmp")
            tmp.write_text(
                json.dumps({"stamp": stamp, "owners": owners}, separators=(",", ":")),
                encoding="utf-8",
            )
            os.replace(tmp, self.owners_cache_file)
        except OSError:
            pass
        return owners

    def _invalidate_owners_cache(self) -> None:
        try:
            if self.owners_cache_file.is_file():
                self.owners_cache_file.unlink()
        except OSError:
            pass

    def _record_history(
        self,
        action: str,
        name: str,
        *,
        old_version: str = "",
        new_version: str = "",
        archive: str = "",
    ) -> None:
        try:
            self.ensure_layout()
            entry = {
                "ts": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
                "action": action,
                "name": name,
                "old_version": old_version,
                "new_version": new_version,
                "archive": archive,
            }
            with self.history_file.open("a", encoding="utf-8") as fh:
                fh.write(json.dumps(entry) + "\n")
        except OSError:
            pass

    def read_history(self, limit: int = 30) -> list[dict]:
        if not self.history_file.is_file():
            return []
        rows: list[dict] = []
        for line in self.history_file.read_text(encoding="utf-8", errors="ignore").splitlines():
            if not line.strip():
                continue
            try:
                rows.append(json.loads(line))
            except json.JSONDecodeError:
                continue
        return rows[-limit:] if limit > 0 else rows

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

    def owns_path(self, target_path: str) -> list[tuple[str, FileEntry]]:
        clean = self._norm_path(target_path.lstrip("/"))
        matches: list[tuple[str, FileEntry]] = []
        for pkgname in self.list_installed():
            for entry in self.get_files(pkgname):
                if self._norm_path(entry.relpath) == clean:
                    matches.append((pkgname, entry))
        return matches

    def why_installed(self, pkgname: str, world_names: list[str]) -> list[list[str]]:
        installed = self.list_installed()
        if pkgname not in installed:
            return []
        world_set = set(world_names)
        if pkgname in world_set:
            return [[pkgname]]

        provided_by: dict[str, list[str]] = {}
        rev_deps: dict[str, set[str]] = {}
        for name, info in installed.items():
            for tok in (name, *info.provides):
                provided_by.setdefault(tok, []).append(name)
        for name, info in installed.items():
            for dep in info.depends:
                for owner in provided_by.get(dep, ()):
                    rev_deps.setdefault(owner, set()).add(name)

        chains: list[list[str]] = []
        queue: list[list[str]] = [[pkgname]]
        seen: set[str] = {pkgname}
        while queue and len(chains) < 10:
            path = queue.pop(0)
            head = path[0]
            for parent in sorted(rev_deps.get(head, ())):
                nxt = [parent, *path]
                if parent in world_set:
                    chains.append(nxt)
                elif parent not in seen:
                    seen.add(parent)
                    queue.append(nxt)
        return chains

    def _safe_target(self, relpath: str) -> Path:
        norm = Path(os.path.normpath(str(self.root / relpath)))
        if norm != self.root and self.root not in norm.parents:
            raise VerificationError(f"Target escapes root {self.root}: {relpath}")
        return norm

    def _other_owned_paths(
        self,
        exclude_pkg: str,
        files_by_pkg: dict[str, list[FileEntry]] | None = None,
    ) -> tuple[set[str], set[str]]:
        """Return normalized (non_dir_paths, dir_paths) owned by packages other than exclude_pkg."""
        non_dirs: set[str] = set()
        dirs: set[str] = set()
        if files_by_pkg is None:
            source = {n: self.get_files(n) for n in self.list_installed() if n != exclude_pkg}
        else:
            source = {n: entries for n, entries in files_by_pkg.items() if n != exclude_pkg}
        for entries in source.values():
            for entry in entries:
                key = self._norm_path(entry.relpath)
                if entry.ftype == "d":
                    dirs.add(key)
                else:
                    non_dirs.add(key)
        return non_dirs, dirs

    def _prune_removed_entries(
        self,
        removed_non_dirs: list[FileEntry],
        candidate_dirs: list[FileEntry],
        other_non_dirs: set[str],
        other_dirs: set[str],
        conffiles: set[str] | None = None,
    ) -> None:
        conf_set = conffiles or set()
        for entry in removed_non_dirs:
            if entry.relpath in conf_set:
                continue
            if self._norm_path(entry.relpath) in other_non_dirs:
                continue
            target = self._safe_target(entry.relpath)
            if target.is_symlink() or target.is_file():
                target.unlink()

        for entry in sorted(candidate_dirs, key=lambda e: len(e.relpath.split("/")), reverse=True):
            if entry.relpath in PROTECTED_DIRS or self._norm_path(entry.relpath) in other_dirs:
                continue
            target = self._safe_target(entry.relpath)
            if target.is_dir() and not target.is_symlink():
                try:
                    target.rmdir()
                except OSError:
                    pass

    def _install_archive_unlocked(
        self,
        archive_path: Path,
        *,
        force: bool = False,
        check_deps: bool = True,
        run_triggers_now: bool = True,
        record_history: bool = True,
        cached_archive_name: str = "",
    ) -> PkgInfo:
        pkg = inspect_package(archive_path)
        info = pkg.pkginfo
        installed = self.list_installed()
        provided_by_installed = {
            prov: name
            for name, inst_info in installed.items()
            for prov in [name, *inst_info.provides]
        }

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
            collisions: list[str] = []
            for e in pkg.files:
                norm_e = self._norm_path(e.relpath)
                if e.ftype != "d":
                    if norm_e in other_non_dirs:
                        collisions.append(e.relpath)
                    elif norm_e in other_dirs:
                        collisions.append(f"{e.relpath} (file vs directory)")
                else:
                    if norm_e in other_non_dirs and e.relpath not in USRMERGE_SYMLINK_DIRS:
                        collisions.append(f"{e.relpath} (directory vs file)")
            if collisions:
                sample = ", ".join(collisions[:5])
                raise PackageConflictError(f"File conflict installing {info.name}: {sample}")

        old_info = installed.get(info.name)
        old_files: list[FileEntry] = self.get_files(info.name) if old_info else []
        old_file_map = {e.relpath: e for e in old_files}

        self.ensure_layout()
        backup_dir = Path(tempfile.mkdtemp(prefix="tx-backup-", dir=self.db_root))
        try:
            cruornew = extract_payload(
                archive_path,
                self.root,
                conffiles=set(info.conffiles),
                old_files=old_file_map,
                backup_dir=backup_dir,
            )
            self.last_cruornew = cruornew
        finally:
            shutil.rmtree(backup_dir, ignore_errors=True)

        if old_files:
            new_norm = {self._norm_path(e.relpath) for e in pkg.files}
            obsolete_non_dirs = [
                e for e in old_files if e.ftype != "d" and self._norm_path(e.relpath) not in new_norm
            ]
            obsolete_dirs = [
                e for e in old_files if e.ftype == "d" and self._norm_path(e.relpath) not in new_norm
            ]
            self._prune_removed_entries(
                obsolete_non_dirs,
                obsolete_dirs,
                other_non_dirs,
                other_dirs,
                conffiles=set(info.conffiles) | set(old_info.conffiles if old_info else ()),
            )

        pkg_db_dir = self.installed_dir / info.name
        pkg_db_dir.mkdir(parents=True, exist_ok=True)
        tmp_info = pkg_db_dir / "PKGINFO.tmp"
        tmp_files = pkg_db_dir / "FILES.tmp"
        tmp_info.write_text(info.to_pkginfo_text(), encoding="utf-8")
        tmp_files.write_text("".join(e.to_line() + "\n" for e in pkg.files), encoding="utf-8")
        os.replace(tmp_info, pkg_db_dir / "PKGINFO")
        os.replace(tmp_files, pkg_db_dir / "FILES")

        install_file = pkg_db_dir / "INSTALL"
        if pkg.install_script is not None:
            install_file.write_text(pkg.install_script, encoding="utf-8")
        elif install_file.exists():
            install_file.unlink()

        self._invalidate_owners_cache()
        if record_history:
            action = "upgrade" if old_info else "install"
            self._record_history(
                action,
                info.name,
                old_version=old_info.full_version if old_info else "",
                new_version=info.full_version,
                archive=cached_archive_name,
            )

        if run_triggers_now and info.triggers:
            run_triggers(set(info.triggers), self.root)

        return info

    def install_archive(
        self,
        archive_path: Path,
        *,
        force: bool = False,
        check_deps: bool = True,
        run_triggers_now: bool = True,
        record_history: bool = True,
        cached_archive_name: str = "",
    ) -> PkgInfo:
        """Install or upgrade a .cruor.tar.zst archive into self.root."""
        with self.locked():
            return self._install_archive_unlocked(
                archive_path,
                force=force,
                check_deps=check_deps,
                run_triggers_now=run_triggers_now,
                record_history=record_history,
                cached_archive_name=cached_archive_name,
            )

    def _remove_package_unlocked(
        self,
        name: str,
        *,
        force: bool = False,
        run_triggers_now: bool = True,
        files_by_pkg: dict[str, list[FileEntry]] | None = None,
        record_history: bool = True,
    ) -> PkgInfo:
        installed = self.list_installed()
        if name not in installed:
            raise VerificationError(f"Package {name!r} is not installed")
        info = installed[name]

        if not force:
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

        old_files = files_by_pkg[name] if (files_by_pkg and name in files_by_pkg) else self.get_files(name)
        other_non_dirs, other_dirs = self._other_owned_paths(exclude_pkg=name, files_by_pkg=files_by_pkg)
        self._prune_removed_entries(
            [e for e in old_files if e.ftype != "d"],
            [e for e in old_files if e.ftype == "d"],
            other_non_dirs,
            other_dirs,
        )

        shutil.rmtree(self.installed_dir / name)
        if files_by_pkg is not None:
            files_by_pkg.pop(name, None)
        self._invalidate_owners_cache()
        if record_history:
            self._record_history("remove", name, old_version=info.full_version)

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
            return self._remove_package_unlocked(name, force=force, run_triggers_now=run_triggers_now)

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
        with self.locked():
            installed = self.list_installed()
            orphans = self.find_orphans(world_names)
            if not orphans or dry_run:
                return [installed[n] for n in orphans] if dry_run else []

            files_by_pkg = {name: self.get_files(name) for name in installed}
            removed: list[PkgInfo] = []
            triggers_to_run: set[str] = set()
            for name in orphans:
                if name not in files_by_pkg:
                    continue
                info = self._remove_package_unlocked(
                    name,
                    force=True,
                    run_triggers_now=False,
                    files_by_pkg=files_by_pkg,
                )
                removed.append(info)
                triggers_to_run.update(info.triggers)
            if triggers_to_run:
                run_triggers(triggers_to_run, self.root)
            return removed

    def verify_package(self, name: str | None = None, *, strict: bool = False) -> list[str]:
        """Verify installed files match recorded types, modes, symlinks, and SHA-256 digests."""
        installed = self.list_installed()
        targets = [name] if name else sorted(installed)
        issues: list[str] = []

        for pkg_name in targets:
            if pkg_name not in installed:
                issues.append(f"{pkg_name}: package not installed")
                continue
            conf_set = set(installed[pkg_name].conffiles)
            for entry in self.get_files(pkg_name):
                path = self._safe_target(entry.relpath)
                if entry.ftype == "d":
                    is_usrmerge = entry.relpath in USRMERGE_SYMLINK_DIRS and path.is_symlink() and path.is_dir()
                    is_tmpfs_dir = entry.relpath.startswith(("var/cache/", "var/tmp/", "tmp/"))
                    if not path.is_dir() or (path.is_symlink() and not is_usrmerge):
                        if strict or not is_tmpfs_dir:
                            issues.append(f"{pkg_name}: missing directory /{entry.relpath}")
                    elif not is_usrmerge and (strict or entry.relpath not in PROTECTED_DIRS):
                        actual_mode = f"{stat.S_IMODE(os.lstat(path).st_mode):04o}"
                        if actual_mode != entry.mode:
                            issues.append(
                                f"{pkg_name}: mode mismatch /{entry.relpath} ({actual_mode} != {entry.mode})"
                            )
                elif entry.ftype == "l":
                    if not path.is_symlink():
                        issues.append(f"{pkg_name}: missing symlink /{entry.relpath}")
                    elif os.readlink(path) != entry.link_target:
                        issues.append(
                            f"{pkg_name}: symlink mismatch /{entry.relpath} "
                            f"({os.readlink(path)!r} != {entry.link_target!r})"
                        )
                elif entry.ftype == "f":
                    is_boot_meta = entry.relpath.startswith(("boot/System.map-", "boot/config-"))
                    is_esp_file = entry.relpath.startswith("boot/")
                    if not path.is_file() or path.is_symlink():
                        if strict or not is_boot_meta:
                            issues.append(f"{pkg_name}: missing file /{entry.relpath}")
                    else:
                        actual_mode = f"{stat.S_IMODE(os.lstat(path).st_mode):04o}"
                        if actual_mode != entry.mode and (strict or not is_esp_file):
                            issues.append(
                                f"{pkg_name}: mode mismatch /{entry.relpath} ({actual_mode} != {entry.mode})"
                            )
                        if (strict or entry.relpath not in conf_set) and sha256_file(path) != entry.sha256:
                            issues.append(f"{pkg_name}: SHA-256 mismatch /{entry.relpath}")

        return issues
