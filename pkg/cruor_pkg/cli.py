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
from .models import CruorPkgError, RecipeError
from .repack import sync_upstream_packages
from .repo import build_index, install_packages, load_index, upgrade_packages


def _default_repo_dir(project_root: Path, libc: str, arch: str) -> Path:
    return project_root / "out" / "repo" / f"{libc}-{arch}"


def _read_pkg_conf(root_path: Path) -> dict[str, str]:
    conf = root_path / "etc" / "cruor-pkg.conf"
    out: dict[str, str] = {}
    if conf.is_file():
        for line in conf.read_text(encoding="utf-8", errors="ignore").splitlines():
            stripped = line.strip()
            if not stripped or stripped.startswith("#") or "=" not in stripped:
                continue
            key, val = stripped.split("=", 1)
            out[key.strip()] = val.strip().strip('"').strip("'")
    return out


def _resolve_pubkey(root_path: Path) -> str | None:
    env_pk = os.environ.get("CRUOR_MINISIGN_PUBKEY", "").strip()
    if env_pk:
        return env_pk
    conf = _read_pkg_conf(root_path)
    return conf.get("MINISIGN_PUBKEY") or None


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
        no_index=args.no_index,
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
    candidate = args_repo.strip() or os.environ.get("CRUOR_REPO", "").strip()
    if not candidate:
        conf = _read_pkg_conf(root_path)
        candidate = conf.get("CRUOR_REPO") or conf.get("REPO") or ""
    if candidate:
        if candidate.startswith(("http://", "https://")):
            return candidate.rstrip("/")
        return Path(candidate).resolve()
    try:
        proj = find_project_root()
    except (FileNotFoundError, RecipeError) as exc:
        raise CruorPkgError(
            "No repository configured (pass --repo <url-or-dir>, set CRUOR_REPO, or edit /etc/cruor-pkg.conf)"
        ) from exc
    return _default_repo_dir(proj, libc, arch)


def _cmd_pkg_install(args: argparse.Namespace) -> int:
    root_path = Path(args.root).resolve()
    target = args.target
    update_world = not args.asdeps and (world_file_path(root_path).is_file() or root_path == Path("/"))

    if target.endswith(".cruor.tar.zst") or Path(target).is_file():
        db = CruorDB(root_path)
        info = db.install_archive(Path(target).resolve(), force=args.force, check_deps=not args.nodeps)
        if update_world:
            add_to_world(root_path, [info.name])
        for cn in db.last_cruornew:
            print(f"CONFIG /{cn} (run cruor-etc to review)")
        print(f"INSTALLED {info.name} {info.full_version} ({info.libc})")
        return 0

    repo_source = _resolve_repo_source(args.repo, root_path, args.libc, args.arch)
    targets = [target, *args.extra_targets]
    pubkey = _resolve_pubkey(root_path)

    def _on_inst(info, is_explicit: bool, cruornew: list[str]) -> None:
        if update_world and is_explicit:
            add_to_world(root_path, [info.name])
        for cn in cruornew:
            print(f"CONFIG /{cn} (run cruor-etc to review)")

    installed = install_packages(
        targets,
        root_path,
        repo_source,
        force=args.force,
        pubkey=pubkey,
        keep_cache=args.keep_cache,
        on_installed=_on_inst,
    )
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


def _cmd_pkg_orphans(args: argparse.Namespace) -> int:
    args.dry_run = True
    return _cmd_pkg_autoremove(args)


def _cmd_pkg_apply(args: argparse.Namespace) -> int:
    root_path = Path(args.root).resolve()
    world = read_world(root_path)
    if not world:
        raise CruorPkgError(f"Empty or missing manifest: {world_file_path(root_path)}")
    repo_source = _resolve_repo_source(args.repo, root_path, args.libc, args.arch)
    pubkey = _resolve_pubkey(root_path)
    installed_now = set(CruorDB(root_path).list_installed())
    missing = [n for n in world if n not in installed_now]
    if missing:
        for info in install_packages(missing, root_path, repo_source, force=args.force, pubkey=pubkey):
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


def _cmd_pkg_search(args: argparse.Namespace) -> int:
    root_path = Path(args.root).resolve()
    repo_source = _resolve_repo_source(args.repo, root_path, args.libc, args.arch)
    repo_map = load_index(repo_source, pubkey=_resolve_pubkey(root_path))
    installed = CruorDB(root_path).list_installed()
    needle = args.query.lower()
    hits = 0
    for name, (info, _) in sorted(repo_map.items()):
        if needle in name.lower() or needle in info.description.lower():
            mark = " [installed]" if name in installed else ""
            print(f"{name} {info.full_version}{mark} - {info.description}")
            hits += 1
    if not hits:
        print(f"No packages matching {args.query!r}.")
    return 0


def _cmd_pkg_info(args: argparse.Namespace) -> int:
    root_path = Path(args.root).resolve()
    db = CruorDB(root_path)
    installed = db.list_installed()
    info = installed.get(args.name)
    source_tag = "installed"
    if info is None:
        repo_source = _resolve_repo_source(args.repo, root_path, args.libc, args.arch)
        repo_map = load_index(repo_source, pubkey=_resolve_pubkey(root_path))
        if args.name not in repo_map:
            raise CruorPkgError(f"Package {args.name!r} not found")
        info = repo_map[args.name][0]
        source_tag = "repository"
    print(f"source = {source_tag}")
    print(info.to_pkginfo_text(), end="")
    return 0


def _cmd_pkg_owns(args: argparse.Namespace) -> int:
    root_path = Path(args.root).resolve()
    matches = CruorDB(root_path).owns_path(args.path)
    if not matches:
        print(f"No package owns {args.path}", file=sys.stderr)
        return 1
    for pkgname, entry in matches:
        print(f"{pkgname}\t{entry.ftype}\t{entry.mode}\t/{entry.relpath}")
    return 0


def _cmd_pkg_why(args: argparse.Namespace) -> int:
    root_path = Path(args.root).resolve()
    world = read_world(root_path)
    chains = CruorDB(root_path).why_installed(args.name, world)
    if not chains:
        print(f"{args.name} is not required by any /etc/cruor-world entry.")
        return 1
    for chain in chains:
        print(" -> ".join(chain))
    return 0


def _cmd_pkg_history(args: argparse.Namespace) -> int:
    rows = CruorDB(Path(args.root).resolve()).read_history(limit=args.limit)
    if not rows:
        print("No transaction history.")
        return 0
    for r in rows:
        ver = r.get("new_version") or r.get("old_version") or "-"
        if r.get("old_version") and r.get("new_version"):
            ver = f"{r['old_version']} -> {r['new_version']}"
        print(f"{r.get('ts', '-')}  {r.get('action', '-'):7s}  {r.get('name', '-')}  {ver}")
    return 0


def _cmd_pkg_undo(args: argparse.Namespace) -> int:
    root_path = Path(args.root).resolve()
    db = CruorDB(root_path)
    rows = db.read_history(limit=1)
    if not rows:
        raise CruorPkgError("No transactions to undo")
    last = rows[-1]
    action = last.get("action")
    name = last.get("name", "")
    if action == "install":
        info = db.remove_package(name, force=args.force)
        remove_from_world(root_path, [name])
        print(f"UNDONE install: removed {info.name} {info.full_version}")
        return 0
    if action in {"remove", "upgrade"}:
        archive_hint = last.get("archive", "")
        if archive_hint and Path(archive_hint).is_file():
            info = db.install_archive(Path(archive_hint), force=args.force)
            print(f"UNDONE {action}: restored {info.name} {info.full_version}")
            return 0
        raise CruorPkgError(
            f"Cannot automatically undo {action} of {name}: previous archive is not cached "
            "(use 'cruor-snap rollback' for full Btrfs rollback)"
        )
    raise CruorPkgError(f"Unsupported history action: {action!r}")


def _cmd_pkg_clean_cache(args: argparse.Namespace) -> int:
    root_path = Path(args.root).resolve()
    cache_dir = root_path / "var" / "cache" / "cruor-pkg"
    if not cache_dir.is_dir():
        print("Cache is already empty.")
        return 0
    freed = 0
    for item in cache_dir.rglob("*"):
        if item.is_file():
            freed += item.stat().st_size
    shutil.rmtree(cache_dir)
    print(f"Cleaned {freed // (1024 * 1024)} MiB from {cache_dir}")
    return 0


def _cmd_pkg_verify(args: argparse.Namespace) -> int:
    db = CruorDB(Path(args.root).resolve())
    issues = db.verify_package(args.name, strict=args.strict)
    for issue in issues:
        print(f"FAIL: {issue}", file=sys.stderr)
    if not issues:
        print("VERIFY OK")
        return 0
    return 1


def _cmd_pkg_index(args: argparse.Namespace) -> int:
    proj = find_project_root()
    repo_dir = Path(args.repo_dir).resolve() if args.repo_dir else _default_repo_dir(proj, args.libc, args.arch)
    idx = build_index(repo_dir, use_cache=not args.no_cache, sign_key=args.sign_key or None)
    print(f"INDEXED {idx}")
    return 0


def _cmd_pkg_upgrade(args: argparse.Namespace) -> int:
    root_path = Path(args.root).resolve()
    repo_source = _resolve_repo_source(args.repo, root_path, args.libc, args.arch)
    upgraded = upgrade_packages(
        args.targets or None,
        root_path,
        repo_source,
        force=args.force,
        pubkey=_resolve_pubkey(root_path),
        keep_cache=args.keep_cache,
    )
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
    pb.add_argument("--no-index", action="store_true", help="Skip rebuilding INDEX.json after build")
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
    pins.add_argument("--keep-cache", action="store_true", help="Keep downloaded archives in /var/cache/cruor-pkg")
    pins.set_defaults(func=_cmd_pkg_install)

    prem = pkg_sub.add_parser("remove", help="Uninstall a package")
    prem.add_argument("name", help="Installed package name")
    prem.add_argument("--root", default="/", help="Target root filesystem path")
    prem.add_argument("--force", action="store_true", help="Ignore reverse dependencies")
    prem.set_defaults(func=_cmd_pkg_remove)

    plist = pkg_sub.add_parser("list", help="List installed packages")
    plist.add_argument("--root", default="/", help="Target root filesystem path")
    plist.set_defaults(func=_cmd_pkg_list)

    psea = pkg_sub.add_parser("search", help="Search repository index")
    psea.add_argument("query", help="Substring to match against name or description")
    psea.add_argument("--root", default="/", help="Target root filesystem path")
    psea.add_argument("--repo", default="", help="Repository directory or URL override")
    psea.set_defaults(func=_cmd_pkg_search)

    pinf = pkg_sub.add_parser("info", help="Display metadata for installed or repository package")
    pinf.add_argument("name", help="Package name")
    pinf.add_argument("--root", default="/", help="Target root filesystem path")
    pinf.add_argument("--repo", default="", help="Repository directory or URL override")
    pinf.set_defaults(func=_cmd_pkg_info)

    pown = pkg_sub.add_parser("owns", help="Show which installed package owns a path")
    pown.add_argument("path", help="Absolute or relative file path")
    pown.add_argument("--root", default="/", help="Target root filesystem path")
    pown.set_defaults(func=_cmd_pkg_owns)

    pwhy = pkg_sub.add_parser("why", help="Show dependency chain from /etc/cruor-world")
    pwhy.add_argument("name", help="Installed package name")
    pwhy.add_argument("--root", default="/", help="Target root filesystem path")
    pwhy.set_defaults(func=_cmd_pkg_why)

    pver = pkg_sub.add_parser("verify", help="Verify installed files against SHA-256 and mode manifest")
    pver.add_argument("name", nargs="?", default=None, help="Optional single package name")
    pver.add_argument("--root", default="/", help="Target root filesystem path")
    pver.add_argument("--strict", action="store_true", help="Also fail on modified conffiles")
    pver.set_defaults(func=_cmd_pkg_verify)

    pidx = pkg_sub.add_parser("index", help="Build INDEX.json for a package repository")
    pidx.add_argument("repo_dir", nargs="?", default="", help="Repository directory")
    pidx.add_argument("--no-cache", action="store_true", help="Rescan all archives")
    pidx.add_argument("--sign-key", default="", help="Sign INDEX.json with minisign secret key")
    pidx.set_defaults(func=_cmd_pkg_index)

    pupg = pkg_sub.add_parser("upgrade", help="Upgrade installed packages from repository")
    pupg.add_argument("targets", nargs="*", help="Optional specific packages to upgrade")
    pupg.add_argument("--root", default="/", help="Target root filesystem path")
    pupg.add_argument("--repo", default="", help="Repository directory or URL override")
    pupg.add_argument("--upstream", action="store_true", help="Also locally repack latest third-party apps from upstream")
    pupg.add_argument("--force", action="store_true", help="Force reinstall/repack")
    pupg.add_argument("--keep-cache", action="store_true", help="Keep downloaded archives in /var/cache/cruor-pkg")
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

    porph = pkg_sub.add_parser("orphans", help="List orphaned packages not listed in /etc/cruor-world")
    porph.add_argument("--root", default="/", help="Target root filesystem path")
    porph.set_defaults(func=_cmd_pkg_orphans)

    phist = pkg_sub.add_parser("history", help="Show package transaction history")
    phist.add_argument("--root", default="/", help="Target root filesystem path")
    phist.add_argument("--limit", type=int, default=30, help="Number of entries to show")
    phist.set_defaults(func=_cmd_pkg_history)

    pundo = pkg_sub.add_parser("undo", help="Undo last recorded transaction")
    pundo.add_argument("--root", default="/", help="Target root filesystem path")
    pundo.add_argument("--force", action="store_true", help="Ignore reverse dependencies")
    pundo.set_defaults(func=_cmd_pkg_undo)

    pcln = pkg_sub.add_parser("clean-cache", help="Clear downloaded archive cache")
    pcln.add_argument("--root", default="/", help="Target root filesystem path")
    pcln.set_defaults(func=_cmd_pkg_clean_cache)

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
