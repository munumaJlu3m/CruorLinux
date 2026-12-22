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
            zstd_cmd = ["zstd", "-q", "-T0", "-10", "-", "-o", str(tmp_archive)]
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


def extract_payload(archive_path: Path, root: Path) -> None:
    """Extract package payload (excluding .cruor metadata) into root atomically."""
    root = root.resolve()
    root.mkdir(parents=True, exist_ok=True)
    zstd_proc = subprocess.Popen(
        ["zstd", "-dc", str(archive_path)],
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    )
    assert zstd_proc.stdout is not None

    is_root_uid = os.geteuid() == 0
    try:
        with tarfile.open(fileobj=zstd_proc.stdout, mode="r|") as tf:
            for member in tf:
                raw_name = member.name.removeprefix("./").lstrip("/")
                if not raw_name or raw_name == "." or raw_name == ".cruor" or raw_name.startswith(".cruor/"):
                    continue

                target = _safe_extract_target(root, raw_name)
                if member.isdir():
                    if target.is_symlink() and target.is_dir():
                        continue
                    if not target.exists():
                        target.mkdir(parents=True, exist_ok=True)
                        os.chmod(target, member.mode & 0o7777)
                        if is_root_uid:
                            os.chown(target, member.uid, member.gid)
                    continue

                target.parent.mkdir(parents=True, exist_ok=True)
                if member.issym():
                    if os.path.lexists(target):
                        if target.is_dir() and not target.is_symlink():
                            raise VerificationError(f"Cannot replace directory with symlink: /{raw_name}")
                        target.unlink()
                    os.symlink(member.linkname, target)
                    if is_root_uid:
                        os.lchown(target, member.uid, member.gid)
                elif member.islnk():
                    link_src = _safe_extract_target(root, member.linkname)
                    if os.path.lexists(target):
                        if target.is_dir() and not target.is_symlink():
                            raise VerificationError(f"Cannot replace directory with hardlink: /{raw_name}")
                        target.unlink()
                    os.link(link_src, target)
                elif member.isreg():
                    src_f = tf.extractfile(member)
                    if src_f is None:
                        raise VerificationError(f"Failed reading archive member: {raw_name}")
                    if os.path.lexists(target) and target.is_dir() and not target.is_symlink():
                        raise VerificationError(f"Cannot replace directory with file: /{raw_name}")
                    tmp_path = target.parent / f".cruor-tmp-{os.getpid()}"
                    try:
                        with tmp_path.open("wb") as dst_f:
                            shutil.copyfileobj(src_f, dst_f, length=1024 * 1024)
                        os.chmod(tmp_path, member.mode & 0o7777)
                        if is_root_uid:
                            os.chown(tmp_path, member.uid, member.gid)
                        os.replace(tmp_path, target)
                    finally:
                        if os.path.lexists(tmp_path):
                            tmp_path.unlink()
                else:
                    raise VerificationError(f"Unsupported tar member type for /{raw_name}")
        while zstd_proc.stdout.read(65536):
            pass
    finally:
        zstd_proc.stdout.close()
        _, zstd_err = zstd_proc.communicate()

    if zstd_proc.returncode != 0:
        raise VerificationError(f"zstd decompression failed: {zstd_err.decode('utf-8', 'replace')}")
