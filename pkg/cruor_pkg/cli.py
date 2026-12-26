"""Command-line interface for CruorLinux orchestration and cruor-pkg."""

from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
from pathlib import Path

from .archive import inspect_package
from .builder import build_recipe, find_project_root, load_profile_env
from .db import CruorDB, add_to_world, read_world, remove_from_world, world_file_path
from .models import CruorPkgError
from .repack import sync_upstream_packages
from .repo import build_index, install_packages, upgrade_packages


def _default_repo_dir(project_root: Path, libc: str, arch: str) -> Path:
    return project_root / "out" / "repo" / f"{libc}-{arch}"


def _cmd_doctor(args: argparse.Namespace) -> int:
    root = find_project_root()
    env = load_profile_env(root, libc=args.libc, arch=args.arch)
    print(f"CruorLinux Root : {root}")
    print(f"Active Profile  : {env['CRUOR_LIBC']}-{env['CRUOR_ARCH']} ({env['CRUOR_TRIPLET']})")
    print(f"Multilib        : {env['CRUOR_MULTILIB']} ({env.get('CRUOR_TRIPLET_32', '-')})")
    print(f"Jobs / Link     : BUILD_JOBS={env['BUILD_JOBS']} LINK_JOBS={env['LINK_JOBS']}")
    print(f"Build TmpDir    : {env['TMPDIR']}")

    required_base = [
        "bash", "gcc", "g++", "ld", "as", "make", "bison", "flex", "m4",
        "gawk", "makeinfo", "python3", "zstd", "tar", "patch", "xz", "bzip2",
        "perl", "sed", "grep", "find", "diff", "curl", "unshare", "mkfs.btrfs",
    ]
    optional_qemu = ["qemu-system-x86_64", "qemu-img", "limine", "bc", "mcopy", "mkfs.fat"]

    missing_base = [t for t in required_base if not shutil.which(t)]
    missing_qemu = [t for t in optional_qemu if not shutil.which(t)]
    ovmf_found = any(
        Path(p).exists()
        for p in (
            "/usr/share/edk2/x64/OVMF_CODE.4m.fd",
            "/usr/share/edk2/x64/OVMF_CODE.fd",
            "/usr/share/OVMF/OVMF_CODE.fd",
        )
    )
    kvm_ok = os.access("/dev/kvm", os.R_OK | os.W_OK)

    print(f"KVM (/dev/kvm)  : {'OK' if kvm_ok else 'UNAVAILABLE'}")
    print(f"Stage 0-1 Tools : {'ALL OK' if not missing_base else 'MISSING: ' + ', '.join(missing_base)}")
    print(
        f"Image/QEMU Tools: {'ALL OK' if (not missing_qemu and ovmf_found) else 'MISSING: ' + ', '.join(missing_qemu + ([] if ovmf_found else ['edk2-ovmf']))}"
    )
    return 0 if not missing_base else 1


def _cmd_profile(args: argparse.Namespace) -> int:
    root = find_project_root()
    env = load_profile_env(root, libc=args.libc, arch=args.arch)
    keys = [
        "CRUOR_LIBC", "CRUOR_ARCH", "CRUOR_TRIPLET", "CRUOR_TRIPLET_32",
        "CRUOR_MULTILIB", "CFLAGS_64", "CFLAGS_32", "BUILD_JOBS", "LINK_JOBS",
        "CRUOR_REPO_DIR", "CRUOR_STAGE0_DIR", "CRUOR_STAGE1_DIR", "CRUOR_ROOTFS_DIR",
    ]
    for k in keys:
        print(f"{k}={env.get(k, '')}")
    return 0


def _cmd_pkg_build(args: argparse.Namespace) -> int:
    built = build_recipe(
        args.target,
        libc=args.libc,
        arch=args.arch,
        build_32bit=not args.no_32bit,
    )
    for path in built:
        print(f"BUILT {path}")
    return 0


def _cmd_pkg_inspect(args: argparse.Namespace) -> int:
    pkg = inspect_package(Path(args.archive))
    print(pkg.pkginfo.to_pkginfo_text(), end="")
    print(f"files_count = {len(pkg.files)}")
    if args.files:
        for f in pkg.files:
            print(f"  {f.ftype} {f.mode} /{f.relpath}" + (f" -> {f.link_target}" if f.link_target else ""))
    return 0


def _resolve_repo_source(args_repo: str, root_path: Path, libc: str, arch: str) -> str | Path:
    """Resolve explicit CLI --repo, CRUOR_REPO env, /etc/cruor-pkg.conf, or host repo dir."""
    candidate = args_repo.strip() or os.environ.get("CRUOR_REPO", "").strip()
    if not candidate:
        conf = root_path / "etc" / "cruor-pkg.conf"
        if conf.is_file():
            for line in conf.read_text(encoding="utf-8").splitlines():
                stripped = line.strip()
                if not stripped or stripped.startswith("#") or "=" not in stripped:
                    continue
                key, val = stripped.split("=", 1)
                if key.strip() in {"CRUOR_REPO", "REPO"} and val.strip():
                    candidate = val.strip().strip('"').strip("'")
                    break
    if candidate:
        if candidate.startswith(("http://", "https://")):
            return candidate.rstrip("/")
        return Path(candidate).resolve()
    try:
        proj = find_project_root()
    except FileNotFoundError as exc:
        raise CruorPkgError(
            "No repository configured (pass --repo <url-or-dir>, set CRUOR_REPO, or edit /etc/cruor-pkg.conf)"
        ) from exc
    return _default_repo_dir(proj, libc, arch)


def _cmd_pkg_install(args: argparse.Namespace) -> int:
    root_path = Path(args.root).resolve()
    target = args.target
    if target.endswith(".cruor.tar.zst") or Path(target).is_file():
        db = CruorDB(root_path)
        info = db.install_archive(Path(target).resolve(), force=args.force, check_deps=not args.nodeps)
        if not args.asdeps and (world_file_path(root_path).is_file() or root_path == Path("/")):
            add_to_world(root_path, [info.name])
        print(f"INSTALLED {info.name} {info.full_version} ({info.libc})")
        return 0

    repo_source = _resolve_repo_source(args.repo, root_path, args.libc, args.arch)
    targets = [target, *args.extra_targets]
    installed = install_packages(targets, root_path, repo_source, force=args.force)
    if not args.asdeps and (world_file_path(root_path).is_file() or root_path == Path("/")):
        add_to_world(root_path, targets)
    for info in installed:
        print(f"INSTALLED {info.name} {info.full_version} ({info.libc})")
    return 0


def _cmd_pkg_remove(args: argparse.Namespace) -> int:
    root_path = Path(args.root).resolve()
    db = CruorDB(root_path)
    info = db.remove_package(args.name, force=args.force)
    remove_from_world(root_path, [args.name])
    print(f"REMOVED {info.name} {info.full_version}")
    return 0


def _cmd_pkg_autoremove(args: argparse.Namespace) -> int:
    root_path = Path(args.root).resolve()
    world = read_world(root_path)
    if not world:
        print("No /etc/cruor-world entries found; skipping autoremove.")
        return 0
    db = CruorDB(root_path)
    removed = db.autoremove_orphans(world, dry_run=args.dry_run)
    prefix = "WOULD REMOVE" if args.dry_run else "AUTOREMOVED"
    for info in removed:
        print(f"{prefix} {info.name} {info.full_version}")
    if not removed:
        print("No orphaned packages.")
    return 0


def _cmd_pkg_apply(args: argparse.Namespace) -> int:
    root_path = Path(args.root).resolve()
    world = read_world(root_path)
    if not world:
        raise CruorPkgError(f"Empty or missing manifest: {world_file_path(root_path)}")
    repo_source = _resolve_repo_source(args.repo, root_path, args.libc, args.arch)
    installed_now = set(CruorDB(root_path).list_installed())
    missing = [n for n in world if n not in installed_now]
    if missing:
        for info in install_packages(missing, root_path, repo_source, force=args.force):
            print(f"INSTALLED {info.name} {info.full_version} ({info.libc})")
    removed = CruorDB(root_path).autoremove_orphans(world, dry_run=args.dry_run)
    prefix = "WOULD REMOVE" if args.dry_run else "AUTOREMOVED"
    for info in removed:
        print(f"{prefix} {info.name} {info.full_version}")
    return 0


def _cmd_pkg_world(args: argparse.Namespace) -> int:
    for name in read_world(Path(args.root).resolve()):
        print(name)
    return 0


def _cmd_pkg_list(args: argparse.Namespace) -> int:
    db = CruorDB(Path(args.root).resolve())
    installed = db.list_installed()
    for name, info in installed.items():
        print(f"{name}\t{info.full_version}\t{info.libc}\t{info.pkgtype}\t{info.size}B")
    return 0


def _cmd_pkg_verify(args: argparse.Namespace) -> int:
    db = CruorDB(Path(args.root).resolve())
    issues = db.verify_package(args.name)
    for issue in issues:
        print(f"FAIL: {issue}", file=sys.stderr)
    if not issues:
        print("VERIFY OK")
        return 0
    return 1


def _cmd_pkg_index(args: argparse.Namespace) -> int:
    proj = find_project_root()
    repo_dir = Path(args.repo_dir).resolve() if args.repo_dir else _default_repo_dir(proj, args.libc, args.arch)
    idx = build_index(repo_dir)
    print(f"INDEXED {idx}")
    return 0


def _cmd_pkg_upgrade(args: argparse.Namespace) -> int:
    root_path = Path(args.root).resolve()
    repo_source = _resolve_repo_source(args.repo, root_path, args.libc, args.arch)
    upgraded = upgrade_packages(args.targets or None, root_path, repo_source, force=args.force)
    if not upgraded:
        print("System packages up to date.")
    for info in upgraded:
        print(f"UPGRADED {info.name} {info.full_version} ({info.libc})")
    if args.upstream:
        res = sync_upstream_packages(None, root_path, force=args.force)
        for name, status, info in res:
            ver = info.full_version if info else "-"
            print(f"UPSTREAM {name}: {status} ({ver})")
    return 0


def _cmd_pkg_sync_upstream(args: argparse.Namespace) -> int:
    root_path = Path(args.root).resolve()
    res = sync_upstream_packages(args.targets or None, root_path, force=args.force)
    for name, status, info in res:
        ver = info.full_version if info else "-"
        print(f"UPSTREAM {name}: {status} ({ver})")
    return 0


def _cmd_script_delegate(script_name: str, args: argparse.Namespace) -> int:
    proj = find_project_root()
    script_path = proj / "scripts" / script_name
    if not script_path.is_file():
        print(f"Script not implemented yet: {script_path}", file=sys.stderr)
        return 2
    env = load_profile_env(proj, libc=args.libc, arch=args.arch)
    cmd = ["bash", str(script_path), *args.script_args]
    res = subprocess.run(cmd, env=env, check=False)
    return res.returncode


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(prog="cruor", description="CruorLinux build and package CLI")
    parser.add_argument("--libc", default="glibc", choices=("glibc", "musl"), help="Target libc profile")
    parser.add_argument("--arch", default="x86_64", help="Target architecture")
    sub = parser.add_subparsers(dest="cmd", required=True)

    p_doc = sub.add_parser("doctor", help="Check host build tools and profile limits")
    p_doc.set_defaults(func=_cmd_doctor)

    p_prof = sub.add_parser("profile", help="Print resolved build profile variables")
    p_prof.set_defaults(func=_cmd_profile)

    p_pkg = sub.add_parser("pkg", help="Package manager and recipe builder")
    pkg_sub = p_pkg.add_subparsers(dest="pkg_cmd", required=True)

    pb = pkg_sub.add_parser("build", help="Build a recipe into .cruor.tar.zst")
    pb.add_argument("target", help="Recipe name or path to recipe.sh")
    pb.add_argument("--no-32bit", action="store_true", help="Skip -32bit multilib subpackage")
    pb.set_defaults(func=_cmd_pkg_build)

    pi = pkg_sub.add_parser("inspect", help="Inspect a .cruor.tar.zst package")
    pi.add_argument("archive", help="Path to .cruor.tar.zst")
    pi.add_argument("--files", action="store_true", help="Print all tracked files")
    pi.set_defaults(func=_cmd_pkg_inspect)

    pins = pkg_sub.add_parser("install", help="Install package archive or repo package")
    pins.add_argument("target", help="Archive file or package name from repository")
    pins.add_argument("extra_targets", nargs="*", help="Additional repo package names")
    pins.add_argument("--root", default="/", help="Target root filesystem path")
    pins.add_argument("--repo", default="", help="Repository directory override")
    pins.add_argument("--force", action="store_true", help="Ignore conflicts")
    pins.add_argument("--nodeps", action="store_true", help="Skip dependency checks on archive install")
    pins.add_argument("--asdeps", action="store_true", help="Do not record package in /etc/cruor-world")
    pins.set_defaults(func=_cmd_pkg_install)

    prem = pkg_sub.add_parser("remove", help="Uninstall a package")
    prem.add_argument("name", help="Installed package name")
    prem.add_argument("--root", default="/", help="Target root filesystem path")
    prem.add_argument("--force", action="store_true", help="Ignore reverse dependencies")
    prem.set_defaults(func=_cmd_pkg_remove)

    plist = pkg_sub.add_parser("list", help="List installed packages")
    plist.add_argument("--root", default="/", help="Target root filesystem path")
    plist.set_defaults(func=_cmd_pkg_list)

    pver = pkg_sub.add_parser("verify", help="Verify installed files against SHA-256 manifest")
    pver.add_argument("name", nargs="?", default=None, help="Optional single package name")
    pver.add_argument("--root", default="/", help="Target root filesystem path")
    pver.set_defaults(func=_cmd_pkg_verify)

    pidx = pkg_sub.add_parser("index", help="Build INDEX.json for a package repository")
    pidx.add_argument("repo_dir", nargs="?", default="", help="Repository directory")
    pidx.set_defaults(func=_cmd_pkg_index)

    pupg = pkg_sub.add_parser("upgrade", help="Upgrade installed packages from repository")
    pupg.add_argument("targets", nargs="*", help="Optional specific packages to upgrade")
    pupg.add_argument("--root", default="/", help="Target root filesystem path")
    pupg.add_argument("--repo", default="", help="Repository directory or URL override")
    pupg.add_argument("--upstream", action="store_true", help="Also locally repack latest third-party apps from upstream")
    pupg.add_argument("--force", action="store_true", help="Force reinstall/repack")
    pupg.set_defaults(func=_cmd_pkg_upgrade)

    psync = pkg_sub.add_parser("sync-upstream", help="Check and locally repack third-party apps directly from upstream")
    psync.add_argument("targets", nargs="*", help="Optional app names (ungoogled-chromium, firefox, steam)")
    psync.add_argument("--root", default="/", help="Target root filesystem path")
    psync.add_argument("--force", action="store_true", help="Force repack even if already latest")
    psync.set_defaults(func=_cmd_pkg_sync_upstream)

    pauto = pkg_sub.add_parser("autoremove", help="Remove orphaned packages not listed in /etc/cruor-world")
    pauto.add_argument("--root", default="/", help="Target root filesystem path")
    pauto.add_argument("--dry-run", action="store_true", help="List orphans without removing")
    pauto.set_defaults(func=_cmd_pkg_autoremove)

    papp = pkg_sub.add_parser("apply", help="Sync installed system to /etc/cruor-world manifest")
    papp.add_argument("--root", default="/", help="Target root filesystem path")
    papp.add_argument("--repo", default="", help="Repository directory or URL override")
    papp.add_argument("--force", action="store_true", help="Ignore conflicts")
    papp.add_argument("--dry-run", action="store_true", help="Do not remove orphans")
    papp.set_defaults(func=_cmd_pkg_apply)

    pwrld = pkg_sub.add_parser("world", help="Print /etc/cruor-world manifest")
    pwrld.add_argument("--root", default="/", help="Target root filesystem path")
    pwrld.set_defaults(func=_cmd_pkg_world)

    for cmd_name, script_file, help_txt in (
        ("stage0", "stage0-toolchain.sh", "Build Stage 0 cross-toolchain and Stage 1 tools"),
        ("chroot", "enter-chroot.sh", "Enter isolated rootless chroot for package builds"),
        ("mkimage", "mkimage.sh", "Build bootable GPT/Btrfs disk image for QEMU or hardware"),
        ("mkiso", "mkiso.sh", "Build single hybrid bootable Live & Installer ISO"),
        ("qemu", "run-qemu.sh", "Boot CruorLinux image or ISO in QEMU/KVM"),
    ):
        ps = sub.add_parser(cmd_name, help=help_txt)
        ps.set_defaults(func=lambda a, sf=script_file: _cmd_script_delegate(sf, a))

    return parser


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    args, unknown = parser.parse_known_args(argv)
    if getattr(args, "cmd", None) in {"stage0", "chroot", "mkimage", "mkiso", "qemu"}:
        args.script_args = unknown
    elif unknown:
        parser.error(f"unrecognized arguments: {' '.join(unknown)}")
    try:
        return args.func(args)
    except CruorPkgError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
