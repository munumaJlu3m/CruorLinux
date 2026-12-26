"""Recipe loader, source fetcher/verifier, and package builder."""

from __future__ import annotations

import json
import os
import shlex
import shutil
import stat
import subprocess
import zipfile
from pathlib import Path
from typing import Any

from .archive import pack_package, sha256_file
from .models import PkgInfo, RecipeError, VerificationError
from .repo import build_index

def _split_words(val: str) -> list[str]:
    return [w for w in val.split() if w]


def find_project_root(start: Path | None = None) -> Path:
    candidates: list[Path] = []
    if start is not None:
        candidates.append(start.resolve())
    if env_root := os.environ.get("CRUOR_ROOT"):
        candidates.append(Path(env_root).resolve())
    candidates.append(Path.cwd().resolve())
    candidates.append(Path(__file__).resolve().parents[2])

    for base in candidates:
        for candidate in (base, *base.parents):
            if (candidate / "profiles" / "common.env").is_file() and (candidate / "cruor").is_file():
                return candidate
    raise RecipeError("Could not locate CruorLinux project root (profiles/common.env)")


def load_profile_env(project_root: Path, libc: str = "glibc", arch: str = "x86_64") -> dict[str, str]:
    """Load common.env and <libc>-<arch>.env in a clean bash subshell."""
    common_env = project_root / "profiles" / "common.env"
    target_env = project_root / "profiles" / f"{libc}-{arch}.env"
    if not common_env.is_file():
        raise RecipeError(f"Missing common profile: {common_env}")
    if not target_env.is_file():
        raise RecipeError(f"Missing target profile: {target_env}")

    clean_host_env = {
        "PATH": "/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin",
        "HOME": str(project_root / "build"),
        "TERM": os.environ.get("TERM", "xterm-256color"),
        "CRUOR_ROOT": str(project_root),
    }
    for var in ("CC32", "CXX32"):
        if val := os.environ.get(var):
            clean_host_env[var] = val
    cmd = [
        "bash",
        "-c",
        f"set -a && source {shlex.quote(str(common_env))} && "
        f"source {shlex.quote(str(target_env))} && env -0",
    ]
    res = subprocess.run(cmd, env=clean_host_env, capture_output=True, check=False)
    if res.returncode != 0:
        raise RecipeError(f"Failed loading profile {libc}-{arch}: {res.stderr.decode('utf-8', 'replace')}")

    parsed: dict[str, str] = {}
    for entry in res.stdout.split(b"\x00"):
        if not entry:
            continue
        k, _, v = entry.decode("utf-8", "replace").partition("=")
        parsed[k] = v
    return parsed


def discover_recipe(target: str, project_root: Path) -> Path:
    """Resolve a recipe.sh path by package name, directory, or file path."""
    candidate = Path(target)
    if candidate.is_file():
        return candidate.resolve()
    if candidate.is_dir() and (candidate / "recipe.sh").is_file():
        return (candidate / "recipe.sh").resolve()

    recipes_dir = project_root / "recipes"
    matches = sorted(recipes_dir.glob(f"*/{target}/recipe.sh"))
    if len(matches) == 1:
        return matches[0].resolve()
    if len(matches) > 1:
        raise RecipeError(f"Multiple recipes match {target!r}: {', '.join(str(m) for m in matches)}")
    raise RecipeError(f"Recipe not found for {target!r} under {recipes_dir}")


_RECIPE_CACHE: dict[tuple[str, int], dict[str, Any]] = {}


def inspect_recipe(recipe_path: Path, profile_env: dict[str, str]) -> dict[str, Any]:
    """Source recipe.sh and return declared metadata and available shell functions."""
    cache_key = (str(recipe_path.resolve()), recipe_path.stat().st_mtime_ns)
    if cache_key in _RECIPE_CACHE:
        return dict(_RECIPE_CACHE[cache_key])
    bash_code = r"""
set -euo pipefail
export RECIPE_DIR="$(cd "$(dirname "$1")" && pwd)"
source "$1"
_fn() { declare -F "$1" >/dev/null 2>&1 && echo "1" || echo "0"; }
python3 -c '
import json, sys
keys = [
    "pkgname", "pkgver", "pkgrel", "pkgdesc", "pkgtype", "arch",
    "libc_support", "multilib", "subpackages", "depends", "depends_musl", "depends_32",
    "makedepends", "provides", "conflicts", "triggers", "conffiles", "options", "source", "sha256",
]
vals = sys.argv[1:]
print(json.dumps(dict(zip(keys + ["has_prepare", "has_build", "has_package", "has_build_32", "has_package_32"], vals))))
' \
  "${pkgname:-}" "${pkgver:-}" "${pkgrel:-1}" "${pkgdesc:-}" "${pkgtype:-source}" "${arch:-x86_64}" \
  "${libc_support[*]:-glibc}" "${multilib:-no}" "${subpackages[*]:-}" "${depends[*]:-}" "${depends_musl[*]:-}" "${depends_32[*]:-}" \
  "${makedepends[*]:-}" "${provides[*]:-}" "${conflicts[*]:-}" "${triggers[*]:-}" "${conffiles[*]:-${backup[*]:-}}" "${options[*]:-}" "${source[*]:-}" "${sha256[*]:-}" \
  "$(_fn prepare)" "$(_fn build)" "$(_fn package)" "$(_fn build_32)" "$(_fn package_32)"
"""
    env = dict(profile_env)
    env["CRUOR_RECIPE"] = str(recipe_path)
    res = subprocess.run(
        ["bash", "-c", bash_code, "_", str(recipe_path)],
        env=env,
        capture_output=True,
        text=True,
        check=False,
    )
    if res.returncode != 0:
        raise RecipeError(f"Failed inspecting {recipe_path}: {res.stderr}")
    data = json.loads(res.stdout)
    for k in ("has_prepare", "has_build", "has_package", "has_build_32", "has_package_32"):
        data[k] = data[k] == "1"
    if not data["pkgname"] or not data["pkgver"]:
        raise RecipeError(f"Recipe {recipe_path} must define pkgname and pkgver")
    _RECIPE_CACHE[cache_key] = dict(data)
    return data


def fetch_sources(
    sources: list[str],
    sha256s: list[str],
    src_cache_dir: Path,
    recipe_dir: Path,
) -> list[Path]:
    """Download or locate declared recipe sources and verify SHA-256 digests."""
    if not sources:
        return []
    if sha256s and len(sha256s) != len(sources):
        raise RecipeError(
            f"Mismatch between source count ({len(sources)}) and sha256 count ({len(sha256s)})"
        )

    src_cache_dir.mkdir(parents=True, exist_ok=True)
    resolved: list[Path] = []

    for idx, src in enumerate(sources):
        if src == "SKIP":
            continue
        expected = sha256s[idx] if sha256s else "SKIP"
        custom_name: str | None = None
        if "::http://" in src or "::https://" in src:
            custom_name, src = src.split("::", 1)
        if src.startswith(("http://", "https://")):
            filename = custom_name or src.rstrip("/").split("/")[-1]
            dest = src_cache_dir / filename
            if not dest.is_file():
                tmp = src_cache_dir / f".part-{filename}.{os.getpid()}"
                try:
                    subprocess.run(
                        [
                            "curl", "-fL",
                            "--connect-timeout", "15",
                            "--speed-limit", "2048",
                            "--speed-time", "15",
                            "--retry", "5",
                            "-o", str(tmp),
                            src,
                        ],
                        check=True,
                    )
                    os.replace(tmp, dest)
                except subprocess.CalledProcessError as exc:
                    if tmp.exists():
                        tmp.unlink()
                    raise RecipeError(f"Failed downloading {src}: {exc}") from exc
        else:
            dest = (recipe_dir / src).resolve()
            if not dest.is_file():
                raise RecipeError(f"Local recipe source not found: {dest}")

        if expected != "SKIP":
            actual = sha256_file(dest)
            if actual != expected:
                raise VerificationError(
                    f"SHA-256 mismatch for {dest.name}: got {actual}, expected {expected}"
                )
        resolved.append(dest)

    return resolved


def _extract_sources(fetched: list[Path], src_root: Path) -> Path:
    src_root.mkdir(parents=True, exist_ok=True)
    archive_exts = (".tar.gz", ".tgz", ".tar.xz", ".txz", ".tar.zst", ".tar.bz2", ".tbz2", ".tar")
    for item in fetched:
        name = item.name
        if name.endswith(archive_exts):
            subprocess.run(["tar", "--no-same-owner", "-xf", str(item), "-C", str(src_root)], check=True)
        elif name.endswith(".zip"):
            if shutil.which("unzip"):
                subprocess.run(["unzip", "-q", "-o", str(item), "-d", str(src_root)], check=True)
            else:
                with zipfile.ZipFile(item) as zf:
                    for info in zf.infolist():
                        target_path = (src_root / info.filename).resolve()
                        if not str(target_path).startswith(str(src_root.resolve()) + os.sep) and target_path != src_root.resolve():
                            raise VerificationError(f"Unsafe zip member path: {info.filename}")
                        if info.is_dir():
                            target_path.mkdir(parents=True, exist_ok=True)
                            continue
                        target_path.parent.mkdir(parents=True, exist_ok=True)
                        mode = (info.external_attr >> 16) & 0o177777
                        if stat.S_ISLNK(mode):
                            os.symlink(zf.read(info).decode("utf-8"), target_path)
                        else:
                            with zf.open(info) as zsrc, open(target_path, "wb") as zdst:
                                shutil.copyfileobj(zsrc, zdst)
                            if mode & 0o777:
                                os.chmod(target_path, mode & 0o777)
        else:
            shutil.copy2(item, src_root / name)

    children = [p for p in src_root.iterdir() if p.is_dir()]
    if len(children) == 1:
        return children[0]
    return src_root


def _run_recipe_phase(
    recipe_path: Path,
    phase: str,
    env: dict[str, str],
    cwd: Path,
) -> None:
    runner = r"""
set -euo pipefail
apply_patches() {
    local patch_dir="$1"
    local p
    for p in "$patch_dir"/*.patch; do
        [ -e "$p" ] || continue
        patch -Np1 -i "$p"
    done
}
export -f apply_patches
source "$1"
"$2"
"""
    res = subprocess.run(
        ["bash", "-c", runner, "_", str(recipe_path), phase],
        cwd=str(cwd),
        env=env,
        check=False,
    )
    if res.returncode != 0:
        raise RecipeError(f"Recipe {recipe_path} failed in phase {phase}() (exit {res.returncode})")


def _sanitize_stage_dir(stage_dir: Path, options: set[str] | None = None) -> None:
    """Remove shared index files, libtool .la files, and optionally strip ELF binaries."""
    opts = options or set()
    info_dir = stage_dir / "usr" / "share" / "info" / "dir"
    if info_dir.is_file() or info_dir.is_symlink():
        info_dir.unlink()

    if "libtool" not in opts:
        for libdir in (stage_dir / "usr" / "lib", stage_dir / "usr" / "lib32"):
            if libdir.is_dir():
                for la in libdir.glob("*.la"):
                    if la.is_file() and not la.is_symlink():
                        la.unlink()

    if "nostrip" not in opts and shutil.which("strip"):
        for root_str, _, files in os.walk(stage_dir):
            if "usr/lib/modules" in root_str or "usr/lib/debug" in root_str or "usr/lib/firmware" in root_str:
                continue
            for fname in files:
                if fname.endswith((".ko", ".a", ".o")):
                    continue
                fpath = Path(root_str) / fname
                if fpath.is_symlink() or not fpath.is_file():
                    continue
                try:
                    with fpath.open("rb") as fh:
                        magic = fh.read(18)
                except OSError:
                    continue
                if len(magic) < 18 or magic[:4] != b"\x7fELF":
                    continue
                e_type = int.from_bytes(magic[16:18], "little")
                if e_type not in (2, 3):
                    continue
                st = os.lstat(fpath)
                orig_mode = stat.S_IMODE(st.st_mode)
                strip_flag = "--strip-debug" if (fname.startswith("ld-linux") or fname.startswith("libpthread")) else "--strip-unneeded"
                if not (orig_mode & 0o200):
                    os.chmod(fpath, orig_mode | 0o200)
                subprocess.run(
                    ["strip", strip_flag, str(fpath)],
                    check=False,
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                )
                os.chmod(fpath, orig_mode)


def build_recipe(
    target: str,
    *,
    project_root: Path | None = None,
    libc: str = "glibc",
    arch: str = "x86_64",
    build_32bit: bool = True,
    no_index: bool = False,
) -> list[Path]:
    """Build 64-bit (and optional 32-bit multilib) .cruor.tar.zst packages from a recipe."""
    root = find_project_root(project_root)
    profile_env = load_profile_env(root, libc=libc, arch=arch)
    recipe_path = discover_recipe(target, root)
    recipe_dir = recipe_path.parent
    meta = inspect_recipe(recipe_path, profile_env)

    supported_libcs = _split_words(meta["libc_support"])
    if libc not in supported_libcs:
        raise RecipeError(
            f"Recipe {meta['pkgname']} supports [{', '.join(supported_libcs)}], not {libc!r}"
        )
    if not meta["has_package"]:
        raise RecipeError(f"Recipe {recipe_path} is missing package() function")

    work_base = Path(profile_env["CRUOR_BUILD_DIR"]) / "work" / f"{meta['pkgname']}-{libc}"
    stage_64 = Path(profile_env["CRUOR_BUILD_DIR"]) / "stage" / f"{meta['pkgname']}-{libc}"
    work_tmp = Path(profile_env["CRUOR_WORK_TMP"])
    repo_dir = Path(profile_env["CRUOR_REPO_DIR"])
    src_cache = Path(profile_env["CRUOR_SRC_DIR"])

    for d in (work_base, stage_64):
        if d.exists():
            shutil.rmtree(d)
    work_tmp.mkdir(parents=True, exist_ok=True)
    work_base.mkdir(parents=True, exist_ok=True)
    stage_64.mkdir(parents=True, exist_ok=True)

    sources = _split_words(meta["source"])
    sha256s = _split_words(meta["sha256"])
    fetched = fetch_sources(sources, sha256s, src_cache, recipe_dir)
    src_root = work_base / "src"
    srcdir = _extract_sources(fetched, src_root)

    run_env = dict(profile_env)
    run_env.update(
        {
            "RECIPE_DIR": str(recipe_dir),
            "WORKDIR": str(work_base),
            "SRCDIR": str(srcdir),
            "PKGDIR": str(stage_64),
        }
    )

    opts = set(_split_words(meta.get("options", "")))
    if meta["pkgtype"] == "repack" and "strip" not in opts:
        opts.add("nostrip")
    zstd_level = int(profile_env.get("CRUOR_ZSTD_LEVEL", "15"))

    if meta["has_prepare"]:
        _run_recipe_phase(recipe_path, "prepare", run_env, srcdir)
    if meta["pkgtype"] != "repack" and meta["has_build"]:
        _run_recipe_phase(recipe_path, "build", run_env, srcdir)
    _run_recipe_phase(recipe_path, "package", run_env, srcdir)
    _sanitize_stage_dir(stage_64, opts)

    deps_raw = meta["depends_musl"] if (libc == "musl" and meta["depends_musl"]) else meta["depends"]
    pkginfo_64 = PkgInfo(
        name=meta["pkgname"],
        version=meta["pkgver"],
        release=meta["pkgrel"],
        arch=meta["arch"],
        libc=libc,
        pkgtype=meta["pkgtype"],
        description=meta["pkgdesc"],
        depends=_split_words(deps_raw),
        provides=_split_words(meta["provides"]),
        conflicts=_split_words(meta["conflicts"]),
        triggers=_split_words(meta["triggers"]),
        conffiles=_split_words(meta.get("conffiles", "")),
    )
    install_script_path = recipe_dir / "install.sh"
    install_script = (
        install_script_path.read_text(encoding="utf-8") if install_script_path.is_file() else None
    )

    built: list[Path] = [
        pack_package(stage_64, pkginfo_64, repo_dir, install_script=install_script, zstd_level=zstd_level)
    ]

    for sp in _split_words(meta.get("subpackages", "")):
        sp_var = sp.replace("-", "_")
        sp_fn = f"package_{sp_var}"
        sp_query = r"""
set -euo pipefail
export RECIPE_DIR="$(cd "$(dirname "$1")" && pwd)"
source "$1"
v="$2"
_get() { eval "printf '%s' \"\${subpkg_${v}_${1}[*]:-}\""; }
python3 -c '
import json, sys
print(json.dumps({
    "desc": sys.argv[1], "depends": sys.argv[2], "depends_musl": sys.argv[3],
    "provides": sys.argv[4], "conflicts": sys.argv[5], "triggers": sys.argv[6],
    "conffiles": sys.argv[7], "has_fn": sys.argv[8] == "1",
}))
' "$(_get desc)" "$(_get depends)" "$(_get depends_musl)" "$(_get provides)" "$(_get conflicts)" "$(_get triggers)" \
  "$(_get conffiles) $(_get backup)" \
  "$(declare -F "package_${v}" >/dev/null 2>&1 && echo 1 || echo 0)"
"""
        sp_res = subprocess.run(
            ["bash", "-c", sp_query, "_", str(recipe_path), sp_var],
            env=run_env,
            capture_output=True,
            text=True,
            check=False,
        )
        if sp_res.returncode != 0:
            raise RecipeError(f"Failed inspecting subpackage {sp} in {recipe_path}: {sp_res.stderr}")
        sp_meta = json.loads(sp_res.stdout)
        if not sp_meta["has_fn"]:
            raise RecipeError(f"Recipe {recipe_path} missing {sp_fn}() for subpackage {sp}")
        stage_sp = Path(profile_env["CRUOR_BUILD_DIR"]) / "stage" / f"{sp}-{libc}"
        if stage_sp.exists():
            shutil.rmtree(stage_sp)
        stage_sp.mkdir(parents=True, exist_ok=True)
        env_sp = dict(run_env)
        env_sp["PKGDIR"] = str(stage_sp)
        _run_recipe_phase(recipe_path, sp_fn, env_sp, srcdir)
        _sanitize_stage_dir(stage_sp, opts)
        sp_deps_raw = sp_meta["depends_musl"] if (libc == "musl" and sp_meta["depends_musl"]) else sp_meta["depends"]
        pkginfo_sp = PkgInfo(
            name=sp,
            version=meta["pkgver"],
            release=meta["pkgrel"],
            arch=meta["arch"],
            libc=libc,
            pkgtype=meta["pkgtype"],
            description=sp_meta["desc"] or meta["pkgdesc"],
            depends=_split_words(sp_deps_raw),
            provides=_split_words(sp_meta["provides"]),
            conflicts=_split_words(sp_meta["conflicts"]),
            triggers=_split_words(sp_meta["triggers"]),
            conffiles=_split_words(sp_meta.get("conffiles", "")),
        )
        built.append(pack_package(stage_sp, pkginfo_sp, repo_dir, zstd_level=zstd_level))
        shutil.rmtree(stage_sp, ignore_errors=True)

    want_32 = (
        build_32bit
        and profile_env.get("CRUOR_MULTILIB") == "yes"
        and meta["multilib"] == "yes"
        and meta["has_package_32"]
    )
    if want_32:
        stage_32 = Path(profile_env["CRUOR_BUILD_DIR"]) / "stage" / f"{meta['pkgname']}-32bit-{libc}"
        if stage_32.exists():
            shutil.rmtree(stage_32)
        stage_32.mkdir(parents=True, exist_ok=True)

        env_32 = dict(run_env)
        env_32["PKGDIR"] = str(stage_32)
        pc_extra = Path(profile_env["CRUOR_BUILD_DIR"]) / "pc32"
        pc_extra.mkdir(parents=True, exist_ok=True)
        ws_pc = Path("/usr/lib/pkgconfig/wayland-scanner.pc")
        if ws_pc.exists():
            link = pc_extra / "wayland-scanner.pc"
            link.unlink(missing_ok=True)
            link.symlink_to(ws_pc)
        env_32["PKG_CONFIG_PATH"] = f"/usr/share/pkgconfig:{pc_extra}"
        env_32["PKG_CONFIG_LIBDIR"] = "/usr/lib32/pkgconfig"
        if meta["has_build_32"]:
            _run_recipe_phase(recipe_path, "build_32", env_32, srcdir)
        _run_recipe_phase(recipe_path, "package_32", env_32, srcdir)
        _sanitize_stage_dir(stage_32, opts)

        if meta["depends_32"].strip():
            deps_32 = _split_words(meta["depends_32"])
        else:
            deps_32 = [meta["pkgname"]]
            for dep in pkginfo_64.depends:
                try:
                    dep_recipe = discover_recipe(dep, root)
                    dep_meta = inspect_recipe(dep_recipe, profile_env)
                    if dep_meta.get("multilib") == "yes" and dep_meta.get("has_package_32"):
                        deps_32.append(f"{dep}-32bit")
                except RecipeError:
                    pass
        pkginfo_32 = PkgInfo(
            name=f"{meta['pkgname']}-32bit",
            version=meta["pkgver"],
            release=meta["pkgrel"],
            arch=meta["arch"],
            libc=libc,
            pkgtype=meta["pkgtype"],
            description=f"{meta['pkgdesc']} (32-bit multilib)".strip(),
            depends=deps_32,
            triggers=_split_words(meta["triggers"]),
        )
        built.append(pack_package(stage_32, pkginfo_32, repo_dir, zstd_level=zstd_level))
        shutil.rmtree(stage_32, ignore_errors=True)

    shutil.rmtree(work_base, ignore_errors=True)
    shutil.rmtree(stage_64, ignore_errors=True)
    if not no_index:
        build_index(repo_dir)
    return built
