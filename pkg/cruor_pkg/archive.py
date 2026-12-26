"""Archive packing, inspection, and extraction for .cruor.tar.zst packages."""

from __future__ import annotations

import hashlib
import os
import shutil
import stat
import subprocess
import tarfile
import tempfile
from datetime import datetime, timezone
from pathlib import Path

from .models import FileEntry, PackageArchive, PkgInfo, VerificationError, validate_relpath


def sha256_file(path: Path) -> str:
    """Compute SHA-256 hex digest of a regular file."""
    h = hashlib.sha256()
    with path.open("rb") as f:
        while chunk := f.read(1024 * 1024):
            h.update(chunk)
    return h.hexdigest()


def _is_tmpfs_mount(path: Path) -> bool:
    best_mp = ""
    best_fs = ""
    try:
        resolved = str(path.resolve())
        for line in Path("/proc/mounts").read_text(encoding="utf-8", errors="ignore").splitlines():
            parts = line.split()
            if len(parts) < 3:
                continue
            mp = parts[1].replace("\\040", " ")
            if (resolved == mp or resolved.startswith(mp.rstrip("/") + "/")) and len(mp) >= len(best_mp):
                best_mp = mp
                best_fs = parts[2]
    except OSError:
        return False
    return best_fs in {"tmpfs", "ramfs"}


def pick_staging_dir(root: Path, min_free_bytes: int = 1024 * 1024 * 1024) -> Path:
    """Select a staging directory with sufficient space, avoiding small tmpfs mounts."""
    var_tmp = root / "var" / "tmp"
    disk_cache = root / "var" / "cache" / "cruor-pkg" / "staging"
    candidates = [disk_cache, var_tmp]
    for cand in candidates:
        parent = cand
        while not parent.exists() and parent != parent.parent:
            parent = parent.parent
        try:
            st = os.statvfs(parent)
            free_bytes = st.f_bavail * st.f_frsize
            if cand is disk_cache and not _is_tmpfs_mount(parent):
                cand.mkdir(parents=True, exist_ok=True)
                return cand
            if not _is_tmpfs_mount(parent) and free_bytes >= min_free_bytes:
                cand.mkdir(parents=True, exist_ok=True)
                return cand
        except OSError:
            continue
    var_tmp.mkdir(parents=True, exist_ok=True)
    return var_tmp


def _scan_dir_recursive(root: Path, current: Path, out: list[FileEntry]) -> int:
    total_size = 0
    with os.scandir(current) as it:
        entries = sorted(it, key=lambda e: e.name)

    for entry in entries:
        path = Path(entry.path)
        rel = validate_relpath(path.relative_to(root).as_posix())
        st = os.lstat(path)
        mode = f"{stat.S_IMODE(st.st_mode):04o}"

        if stat.S_ISLNK(st.st_mode):
            out.append(
                FileEntry(
                    relpath=rel,
                    ftype="l",
                    mode=mode,
                    sha256="-",
                    size=0,
                    link_target=os.readlink(path),
                )
            )
        elif stat.S_ISDIR(st.st_mode):
            out.append(
                FileEntry(
                    relpath=rel,
                    ftype="d",
                    mode=mode,
                    sha256="-",
                    size=0,
                )
            )
            total_size += _scan_dir_recursive(root, path, out)
        elif stat.S_ISREG(st.st_mode):
            digest = sha256_file(path)
            out.append(
                FileEntry(
                    relpath=rel,
                    ftype="f",
                    mode=mode,
                    sha256=digest,
                    size=st.st_size,
                )
            )
            total_size += st.st_size
        else:
            raise VerificationError(f"Unsupported special file type in stage dir: {rel}")

    return total_size


def scan_stage_dir(stage_dir: Path) -> tuple[list[FileEntry], int]:
    """Scan a package staging directory and return sorted FileEntry items + total size."""
    if not stage_dir.is_dir():
        raise VerificationError(f"Stage directory does not exist: {stage_dir}")
    if (stage_dir / ".cruor").exists():
        raise VerificationError("Stage directory must not contain reserved .cruor directory")

    entries: list[FileEntry] = []
    total_size = _scan_dir_recursive(stage_dir, stage_dir, entries)
    return entries, total_size


def pack_package(
    stage_dir: Path,
    pkginfo: PkgInfo,
    out_dir: Path,
    install_script: str | None = None,
    *,
    zstd_level: int = 10,
) -> Path:
    """Create a .cruor.tar.zst binary package from stage_dir."""
    entries, total_size = scan_stage_dir(stage_dir)
    pkginfo.size = total_size
    if not pkginfo.build_date:
        pkginfo.build_date = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    out_dir.mkdir(parents=True, exist_ok=True)
    archive_path = out_dir / pkginfo.filename

    meta_parent = Path(tempfile.mkdtemp(prefix=f".meta-{pkginfo.name}-", dir=out_dir))
    try:
        meta_dir = meta_parent / ".cruor"
        meta_dir.mkdir(mode=0o755)
        (meta_dir / "PKGINFO").write_text(pkginfo.to_pkginfo_text(), encoding="utf-8")
        files_text = "".join(entry.to_line() + "\n" for entry in entries)
        (meta_dir / "FILES").write_text(files_text, encoding="utf-8")
        if install_script is not None:
            (meta_dir / "INSTALL").write_text(install_script, encoding="utf-8")

        stage_children = sorted(p.name for p in stage_dir.iterdir())
        tar_cmd = [
            "tar",
            "--sort=name",
            "--owner=0",
            "--group=0",
            "--numeric-owner",
            "-cf",
            "-",
            "-C",
            str(meta_parent),
            ".cruor",
        ]
        if stage_children:
            tar_cmd.extend(["-C", str(stage_dir), *stage_children])

        tmp_archive = out_dir / f".tmp-{archive_path.name}.{os.getpid()}"
        try:
            tar_proc = subprocess.Popen(tar_cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
            zstd_cmd = ["zstd", "-q", "-T0", f"-{int(zstd_level)}", "-", "-o", str(tmp_archive)]
            zstd_proc = subprocess.Popen(
                zstd_cmd,
                stdin=tar_proc.stdout,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
            )
            assert tar_proc.stdout is not None
            tar_proc.stdout.close()

            _, zstd_err = zstd_proc.communicate()
            _, tar_err = tar_proc.communicate()
            if tar_proc.returncode != 0:
                raise VerificationError(f"tar failed: {tar_err.decode('utf-8', 'replace')}")
            if zstd_proc.returncode != 0:
                raise VerificationError(f"zstd failed: {zstd_err.decode('utf-8', 'replace')}")

            os.replace(tmp_archive, archive_path)
        finally:
            if tmp_archive.exists():
                tmp_archive.unlink()
    finally:
        shutil.rmtree(meta_parent, ignore_errors=True)

    return archive_path


def inspect_package(archive_path: Path) -> PackageArchive:
    """Read .cruor metadata and file manifest from a .cruor.tar.zst archive."""
    if not archive_path.is_file():
        raise VerificationError(f"Package archive not found: {archive_path}")

    zstd_proc = subprocess.Popen(
        ["zstd", "-dc", str(archive_path)],
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    )
    assert zstd_proc.stdout is not None

    pkginfo_text: str | None = None
    files_text: str | None = None
    install_script: str | None = None

    try:
        with tarfile.open(fileobj=zstd_proc.stdout, mode="r|") as tf:
            for member in tf:
                clean_name = member.name.removeprefix("./").lstrip("/")
                if clean_name == ".cruor/PKGINFO":
                    extracted = tf.extractfile(member)
                    if extracted is not None:
                        pkginfo_text = extracted.read().decode("utf-8")
                elif clean_name == ".cruor/FILES":
                    extracted = tf.extractfile(member)
                    if extracted is not None:
                        files_text = extracted.read().decode("utf-8")
                elif clean_name == ".cruor/INSTALL":
                    extracted = tf.extractfile(member)
                    if extracted is not None:
                        install_script = extracted.read().decode("utf-8")
                elif clean_name != ".cruor" and not clean_name.startswith(".cruor/"):
                    validate_relpath(clean_name)
        while zstd_proc.stdout.read(65536):
            pass
    finally:
        zstd_proc.stdout.close()
        _, zstd_err = zstd_proc.communicate()

    if zstd_proc.returncode != 0:
        raise VerificationError(f"Corrupted zstd stream in {archive_path}: {zstd_err.decode('utf-8', 'replace')}")
    if pkginfo_text is None or files_text is None:
        raise VerificationError(f"Archive {archive_path} is missing .cruor/PKGINFO or .cruor/FILES")

    pkginfo = PkgInfo.from_pkginfo_text(pkginfo_text)
    files = [FileEntry.from_line(line) for line in files_text.splitlines() if line.strip()]
    return PackageArchive(
        path=str(archive_path),
        pkginfo=pkginfo,
        files=files,
        install_script=install_script,
    )


def _safe_extract_target(root: Path, relpath: str) -> Path:
    clean = validate_relpath(relpath)
    target = root / clean
    resolved_root = root.resolve()
    resolved_parent = target.parent.resolve()
    if resolved_parent != resolved_root and resolved_root not in resolved_parent.parents:
        raise VerificationError(f"Extraction escapes root {resolved_root}: {clean}")
    return target


def _write_temp_file(src_f, dest_parent: Path, uid: int, gid: int, mode: int, is_root: bool) -> Path:
    tmp_path = dest_parent / f".cruor-tmp-{os.getpid()}-{os.urandom(4).hex()}"
    try:
        with tmp_path.open("wb") as dst_f:
            shutil.copyfileobj(src_f, dst_f, length=1024 * 1024)
        if is_root:
            os.chown(tmp_path, uid, gid)
        os.chmod(tmp_path, mode & 0o7777)
        return tmp_path
    except BaseException:
        if os.path.lexists(tmp_path):
            tmp_path.unlink()
        raise


def extract_payload(
    archive_path: Path,
    root: Path,
    *,
    conffiles: set[str] | None = None,
    old_files: dict[str, FileEntry] | None = None,
    backup_dir: Path | None = None,
) -> list[str]:
    """Extract package payload into root with conffile preservation and rollback support."""
    root = root.resolve()
    root.mkdir(parents=True, exist_ok=True)
    conf_set = set(conffiles or ())
    old_map = old_files or {}
    cruornew_paths: list[str] = []

    zstd_proc = subprocess.Popen(
        ["zstd", "-dc", str(archive_path)],
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    )
    assert zstd_proc.stdout is not None

    is_root_uid = os.geteuid() == 0
    deferred_hardlinks: list[tuple[str, str, Path]] = []
    rollback_restore: list[tuple[Path, Path]] = []
    rollback_remove: list[Path] = []
    rollback_modes: list[tuple[Path, int, int, int]] = []
    backed_up_targets: set[Path] = set()
    seq = 0

    def _backup_existing(target: Path) -> None:
        nonlocal seq
        if backup_dir is None or target in backed_up_targets:
            return
        if os.path.lexists(target):
            backed_up_targets.add(target)
            bpath = backup_dir / f"b-{seq}"
            seq += 1
            try:
                os.replace(target, bpath)
            except OSError:
                if target.is_symlink():
                    os.symlink(os.readlink(target), bpath)
                    target.unlink()
                else:
                    shutil.copy2(target, bpath, follow_symlinks=False)
                    target.unlink()
            rollback_restore.append((bpath, target))
        else:
            rollback_remove.append(target)

    def _ensure_parent(parent: Path) -> None:
        missing: list[Path] = []
        cur = parent
        while not cur.exists() and cur != root and root in cur.parents:
            missing.append(cur)
            cur = cur.parent
        for d in reversed(missing):
            d.mkdir(exist_ok=True)
            rollback_remove.append(d)

    def _rollback() -> None:
        for bpath, target in reversed(rollback_restore):
            try:
                if os.path.lexists(target) and not (target.is_dir() and not target.is_symlink()):
                    target.unlink()
                os.replace(bpath, target)
            except OSError:
                try:
                    shutil.copy2(bpath, target, follow_symlinks=False)
                except OSError:
                    pass
        for path in reversed(rollback_remove):
            try:
                if path.is_symlink() or path.is_file():
                    path.unlink()
                elif path.is_dir():
                    path.rmdir()
            except OSError:
                pass
        for path, old_mode, old_uid, old_gid in reversed(rollback_modes):
            try:
                if is_root_uid:
                    os.chown(path, old_uid, old_gid)
                os.chmod(path, old_mode)
            except OSError:
                pass

    try:
        with tarfile.open(fileobj=zstd_proc.stdout, mode="r|") as tf:
            for member in tf:
                raw_name = member.name.removeprefix("./").lstrip("/")
                if not raw_name or raw_name == "." or raw_name == ".cruor" or raw_name.startswith(".cruor/"):
                    continue

                clean_rel = validate_relpath(raw_name)
                target = _safe_extract_target(root, clean_rel)

                if member.isdir():
                    if target.is_symlink() and target.is_dir():
                        continue
                    if not target.exists():
                        _ensure_parent(target.parent)
                        target.mkdir(parents=True, exist_ok=True)
                        rollback_remove.append(target)
                        if is_root_uid:
                            os.chown(target, member.uid, member.gid)
                        os.chmod(target, member.mode & 0o7777)
                    elif target.is_dir():
                        st = os.lstat(target)
                        cur_mode = stat.S_IMODE(st.st_mode)
                        want_mode = member.mode & 0o7777
                        if cur_mode != want_mode or (is_root_uid and (st.st_uid != member.uid or st.st_gid != member.gid)):
                            rollback_modes.append((target, cur_mode, st.st_uid, st.st_gid))
                            if is_root_uid:
                                os.chown(target, member.uid, member.gid)
                            os.chmod(target, want_mode)
                    else:
                        raise VerificationError(f"Cannot replace non-directory with directory: /{clean_rel}")
                    continue

                _ensure_parent(target.parent)
                if member.issym():
                    if clean_rel in conf_set and os.path.lexists(target):
                        old_entry = old_map.get(clean_rel)
                        if target.is_symlink() and os.readlink(target) == member.linkname:
                            continue
                        if not (old_entry and old_entry.ftype == "l" and target.is_symlink() and os.readlink(target) == old_entry.link_target):
                            alt = target.parent / f"{target.name}.cruornew"
                            if os.path.lexists(alt):
                                alt.unlink()
                            os.symlink(member.linkname, alt)
                            if is_root_uid:
                                os.lchown(alt, member.uid, member.gid)
                            cruornew_paths.append(f"{clean_rel}.cruornew")
                            continue
                    if os.path.lexists(target):
                        if target.is_dir() and not target.is_symlink():
                            raise VerificationError(f"Cannot replace directory with symlink: /{clean_rel}")
                        _backup_existing(target)
                    else:
                        rollback_remove.append(target)
                    os.symlink(member.linkname, target)
                    if is_root_uid:
                        os.lchown(target, member.uid, member.gid)
                elif member.islnk():
                    deferred_hardlinks.append((clean_rel, member.linkname, target))
                elif member.isreg():
                    src_f = tf.extractfile(member)
                    if src_f is None:
                        raise VerificationError(f"Failed reading archive member: {clean_rel}")
                    if os.path.lexists(target) and target.is_dir() and not target.is_symlink():
                        raise VerificationError(f"Cannot replace directory with file: /{clean_rel}")

                    tmp_path = _write_temp_file(src_f, target.parent, member.uid, member.gid, member.mode, is_root_uid)
                    try:
                        if clean_rel in conf_set and os.path.lexists(target):
                            new_sha = sha256_file(tmp_path)
                            cur_is_file = target.is_file() and not target.is_symlink()
                            cur_sha = sha256_file(target) if cur_is_file else ""
                            old_entry = old_map.get(clean_rel)
                            if cur_is_file and cur_sha == new_sha:
                                tmp_path.unlink()
                                continue
                            if not (old_entry and old_entry.ftype == "f" and cur_is_file and cur_sha == old_entry.sha256):
                                alt = target.parent / f"{target.name}.cruornew"
                                rollback_remove.append(alt) if not os.path.lexists(alt) else None
                                os.replace(tmp_path, alt)
                                cruornew_paths.append(f"{clean_rel}.cruornew")
                                continue
                        if os.path.lexists(target):
                            _backup_existing(target)
                        else:
                            rollback_remove.append(target)
                        os.replace(tmp_path, target)
                    finally:
                        if os.path.lexists(tmp_path):
                            tmp_path.unlink()
                else:
                    raise VerificationError(f"Unsupported tar member type for /{clean_rel}")

        for clean_rel, linkname, target in deferred_hardlinks:
            link_src = _safe_extract_target(root, linkname)
            if not os.path.lexists(link_src):
                raise VerificationError(f"Hardlink source missing for /{clean_rel}: /{linkname}")
            if os.path.lexists(target):
                if target.is_dir() and not target.is_symlink():
                    raise VerificationError(f"Cannot replace directory with hardlink: /{clean_rel}")
                _backup_existing(target)
            else:
                rollback_remove.append(target)
            os.link(link_src, target)

        while zstd_proc.stdout.read(65536):
            pass
    except BaseException:
        _rollback()
        raise
    finally:
        zstd_proc.stdout.close()
        _, zstd_err = zstd_proc.communicate()

    if zstd_proc.returncode != 0:
        _rollback()
        raise VerificationError(f"zstd decompression failed: {zstd_err.decode('utf-8', 'replace')}")

    return cruornew_paths
