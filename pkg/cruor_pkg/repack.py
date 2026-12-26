"""Client-side upstream binary repackaging (ungoogled-chromium, firefox, steam)."""

from __future__ import annotations

import json
import re
import shutil
import subprocess
import tempfile
import urllib.error
import urllib.request
from pathlib import Path

from .archive import pack_package, pick_staging_dir, sha256_file
from .db import CruorDB
from .models import PkgInfo, VerificationError

_FALLBACK_DEPENDS: dict[str, list[str]] = {
    "steam": [
        "glibc", "glibc-32bit", "gcc-libs", "gcc-libs-32bit", "bash", "python",
        "tar", "xz", "xz-32bit", "bzip2", "bzip2-32bit", "zlib-ng", "zlib-ng-32bit",
        "zstd", "zstd-32bit", "curl", "coreutils", "expat", "expat-32bit",
        "libffi", "libffi-32bit", "libxml2", "libxml2-32bit", "pcre2", "pcre2-32bit",
        "libpng", "libpng-32bit", "ncurses", "ncurses-32bit", "libxcrypt",
        "libxcrypt-32bit", "openssl", "openssl-32bit", "elfutils", "elfutils-32bit",
        "util-linux", "util-linux-32bit", "eudev", "eudev-32bit", "pixman",
        "pixman-32bit", "wayland", "wayland-32bit", "libpciaccess", "libpciaccess-32bit",
        "libdrm", "libdrm-32bit", "libxau", "libxau-32bit", "libxdmcp",
        "libxdmcp-32bit", "libxcb", "libxcb-32bit", "libx11", "libx11-32bit",
        "libxext", "libxext-32bit", "libxi", "libxi-32bit", "libxfixes",
        "libxfixes-32bit", "libxrender", "libxrender-32bit", "libxrandr",
        "libxrandr-32bit", "libxcursor", "libxcursor-32bit", "libxxf86vm",
        "libxxf86vm-32bit", "libxshmfence", "libxshmfence-32bit", "libxkbcommon",
        "libxkbcommon-32bit", "libglvnd", "libglvnd-32bit", "mesa", "mesa-32bit",
        "vulkan-loader", "vulkan-loader-32bit", "alsa-lib", "alsa-lib-32bit",
        "pipewire", "pipewire-32bit", "dbus", "dbus-32bit", "freetype",
        "freetype-32bit", "fontconfig", "fontconfig-32bit", "nspr", "nss",
    ],
    "ungoogled-chromium": [
        "glibc", "gcc-libs", "glib", "nspr", "nss", "at-spi2-core", "dbus",
        "cups", "expat", "libxcb", "libxkbcommon", "alsa-lib", "mesa", "libx11",
        "libxext", "cairo", "pango", "eudev", "libxcomposite", "libxdamage",
        "libxfixes", "libxrandr", "dejavu-fonts",
    ],
    "firefox": [
        "glibc", "gcc-libs", "gtk3", "glib", "nspr", "nss", "dbus", "cairo",
        "pango", "freetype", "fontconfig", "gdk-pixbuf", "alsa-lib", "libx11",
        "libxext", "libxfixes", "libxi", "libxrandr", "libxcursor", "libxdamage",
        "libxcomposite", "dejavu-fonts",
    ],
}

DEFAULT_UPSTREAMS = {
    "ungoogled-chromium": "https://api.github.com/repos/ungoogled-software/ungoogled-chromium-portablelinux/releases/latest",
    "firefox": "https://download.mozilla.org/?product=firefox-latest-ssl&os=linux64&lang=en-US",
    "steam": "https://repo.steampowered.com/steam/archive/stable/steam_latest.deb",
}

_PRE_TAGS = {
    "dev": -4,
    "alpha": -3,
    "a": -3,
    "beta": -2,
    "b": -2,
    "pre": -1,
    "rc": -1,
}
_TOKEN_RE = re.compile(r"(\d+|[A-Za-z]+)")


def _default_depends(pkgname: str) -> list[str]:
    recipe = Path(__file__).resolve().parents[2] / "recipes" / "05-repack" / pkgname / "recipe.sh"
    if recipe.is_file():
        res = subprocess.run(
            ["bash", "-c", 'source "$1" && printf "%s\\n" "${depends[*]:-}"', "_", str(recipe)],
            capture_output=True,
            text=True,
            check=False,
        )
        if res.returncode == 0 and res.stdout.strip():
            return res.stdout.split()
    return list(_FALLBACK_DEPENDS.get(pkgname, []))


def _tokenize_ver(raw: str) -> list[tuple[int, int | str]]:
    tokens: list[tuple[int, int | str]] = []
    for seg in raw.replace("-", ".").replace("_", ".").split("."):
        if not seg:
            continue
        for match in _TOKEN_RE.findall(seg):
            if match.isdigit():
                tokens.append((1, int(match)))
            else:
                low = match.lower()
                if low in _PRE_TAGS:
                    tokens.append((0, _PRE_TAGS[low]))
                else:
                    tokens.append((2, low))
    return tokens


def _split_epoch(version: str) -> tuple[int, str]:
    if ":" in version:
        ep, rest = version.split(":", 1)
        if ep.isdigit():
            return int(ep), rest
    return 0, version


def version_key(version: str, release: str = "1") -> tuple:
    """Return a comparable key handling Debian epochs and pre-release tags."""
    epoch, ver_body = _split_epoch(version)
    ver_tokens = _tokenize_ver(ver_body)
    rel_tokens = _tokenize_ver(release)
    # Pad stream comparison so a pre-release token (0, ...) sorts strictly below missing token (1, 0)
    return (epoch, tuple(ver_tokens), tuple(rel_tokens))


def _compare_token_streams(a: list[tuple[int, int | str]], b: list[tuple[int, int | str]]) -> int:
    maxlen = max(len(a), len(b))
    for i in range(maxlen):
        ta = a[i] if i < len(a) else None
        tb = b[i] if i < len(b) else None
        if ta == tb:
            continue
        if ta is None:
            return 1 if tb[0] == 0 else -1
        if tb is None:
            return -1 if ta[0] == 0 else 1
        if ta[0] != tb[0]:
            return -1 if ta[0] < tb[0] else 1
        if ta[1] != tb[1]:
            return -1 if ta[1] < tb[1] else 1
    return 0


def compare_versions(a_ver: str, a_rel: str, b_ver: str, b_rel: str) -> int:
    ea, va = _split_epoch(a_ver)
    eb, vb = _split_epoch(b_ver)
    if ea != eb:
        return -1 if ea < eb else 1
    vc = _compare_token_streams(_tokenize_ver(va), _tokenize_ver(vb))
    if vc != 0:
        return vc
    return _compare_token_streams(_tokenize_ver(a_rel), _tokenize_ver(b_rel))


def is_newer_version(cand_ver: str, cand_rel: str, cur_ver: str, cur_rel: str) -> bool:
    """Return True if candidate (ver, rel) is strictly newer than current (ver, rel)."""
    return compare_versions(cand_ver, cand_rel, cur_ver, cur_rel) > 0


def _http_get_json(url: str) -> dict:
    req = urllib.request.Request(
        url,
        headers={"Accept": "application/vnd.github+json", "User-Agent": "cruor-pkg/0.3"},
    )
    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            return json.loads(resp.read().decode("utf-8"))
    except (urllib.error.URLError, urllib.error.HTTPError, json.JSONDecodeError, OSError) as exc:
        raise VerificationError(f"Failed upstream query {url}: {exc}") from exc


def _http_get_text(url: str) -> str | None:
    req = urllib.request.Request(url, headers={"User-Agent": "cruor-pkg/0.3"})
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            return resp.read().decode("utf-8", errors="ignore")
    except urllib.error.HTTPError as exc:
        exc.close()
        return None
    except (urllib.error.URLError, OSError):
        return None


def _http_download(url: str, dest: Path) -> None:
    req = urllib.request.Request(url, headers={"User-Agent": "cruor-pkg/0.3"})
    try:
        with urllib.request.urlopen(req, timeout=300) as resp, dest.open("wb") as fh:
            shutil.copyfileobj(resp, fh)
    except (urllib.error.URLError, urllib.error.HTTPError, OSError) as exc:
        raise VerificationError(f"Failed upstream download {url}: {exc}") from exc


def _verify_sha256(path: Path, expected: str, label: str) -> None:
    clean = expected.removeprefix("sha256:").strip().lower()
    if len(clean) != 64:
        return
    actual = sha256_file(path).lower()
    if actual != clean:
        raise VerificationError(f"SHA-256 mismatch for {label}: {actual} != {clean}")


def extract_ar_members(deb_path: Path, out_dir: Path) -> dict[str, Path]:
    """Extract members from an ar (.deb) archive without requiring external binutils/ar."""
    out_dir.mkdir(parents=True, exist_ok=True)
    members: dict[str, Path] = {}
    with deb_path.open("rb") as fh:
        magic = fh.read(8)
        if magic != b"!<arch>\n":
            raise VerificationError(f"Invalid .deb/ar header in {deb_path}")
        while True:
            hdr = fh.read(60)
            if not hdr:
                break
            if len(hdr) != 60 or hdr[58:60] != b"`\n":
                raise VerificationError(f"Corrupt ar member header in {deb_path}")
            raw_name = hdr[:16].decode("ascii", errors="replace").strip()
            name = raw_name.rstrip("/")
            size = int(hdr[48:58].decode("ascii").strip())
            data = fh.read(size)
            if len(data) != size:
                raise VerificationError(f"Truncated ar member {name} in {deb_path}")
            if size % 2 == 1:
                fh.read(1)
            safe_name = Path(name).name
            dest = out_dir / safe_name
            dest.write_bytes(data)
            members[safe_name] = dest
    return members


def _parse_deb_version(control_archive: Path) -> str:
    res = subprocess.run(
        ["tar", "-xO", "-f", str(control_archive), "./control"],
        capture_output=True,
        text=True,
        check=False,
    )
    if res.returncode != 0:
        res = subprocess.run(
            ["tar", "-xO", "-f", str(control_archive), "control"],
            capture_output=True,
            text=True,
            check=True,
        )
    for line in res.stdout.splitlines():
        if line.startswith("Version:"):
            raw = line.split(":", 1)[1].strip()
            return raw.rsplit("-", 1)[0] if "-" in raw else raw
    raise VerificationError(f"Missing Version field in {control_archive}")


def _split_tag_ver(tag: str) -> tuple[str, str]:
    clean = tag.lstrip("v")
    if "-" in clean:
        base, rel = clean.rsplit("-", 1)
        if rel.isdigit():
            return base, rel
    return clean, "1"


def _find_sha256_in_sums(text: str, filename: str) -> str:
    for line in text.splitlines():
        parts = line.strip().split()
        if len(parts) >= 2 and len(parts[0]) == 64:
            target = parts[1].lstrip("*")
            if target == filename or target.endswith(f"/{filename}"):
                return parts[0]
    return ""


def _repack_ungoogled_chromium(
    root: Path,
    db: CruorDB,
    installed: dict[str, PkgInfo],
    *,
    force: bool = False,
    api_url: str = "",
) -> PkgInfo | None:
    meta = _http_get_json(api_url or DEFAULT_UPSTREAMS["ungoogled-chromium"])
    tag = str(meta.get("tag_name", "")).strip()
    if not tag:
        raise VerificationError("Upstream release metadata missing tag_name")
    ver, rel = _split_tag_ver(tag)

    existing = installed.get("ungoogled-chromium")
    if not force and existing is not None and not is_newer_version(ver, rel, existing.version, existing.release):
        return None

    asset_url = ""
    asset_name = ""
    expected_sha = ""
    sha_asset_url = ""
    for a in meta.get("assets", []):
        name = str(a.get("name", ""))
        if name.endswith("-x86_64_linux.tar.xz") or name.endswith("-x86_64.tar.xz"):
            asset_url = str(a.get("browser_download_url", ""))
            asset_name = name
            expected_sha = str(a.get("digest", "") or "")
        elif name.lower().endswith(("sha256", "sha256sums")):
            sha_asset_url = str(a.get("browser_download_url", ""))
    if not asset_url:
        raise VerificationError(f"No Linux x86_64 tar.xz asset found in ungoogled-chromium release {tag}")

    cache_parent = pick_staging_dir(root)
    with tempfile.TemporaryDirectory(prefix="cruor-repack-uc-", dir=cache_parent) as td:
        tmp = Path(td)
        tarball = tmp / asset_name
        _http_download(asset_url, tarball)
        if not expected_sha and sha_asset_url:
            sums = _http_get_text(sha_asset_url)
            if sums:
                expected_sha = _find_sha256_in_sums(sums, asset_name)
        if expected_sha:
            _verify_sha256(tarball, expected_sha, asset_name)

        stage = tmp / "stage"
        app_dir = stage / "usr" / "lib" / "ungoogled-chromium"
        bin_dir = stage / "usr" / "bin"
        desk_dir = stage / "usr" / "share" / "applications"
        icon_dir = stage / "usr" / "share" / "icons" / "hicolor" / "48x48" / "apps"
        for d in (app_dir, bin_dir, desk_dir, icon_dir):
            d.mkdir(parents=True, exist_ok=True)

        subprocess.run(
            ["tar", "--no-same-owner", "--strip-components=1", "-xJf", str(tarball), "-C", str(app_dir)],
            check=True,
        )
        for exe in ("chrome", "chrome_crashpad_handler", "chrome-wrapper", "chrome_sandbox", "chromedriver"):
            p = app_dir / exe
            if p.is_file():
                p.chmod(0o755)
        logo = app_dir / "product_logo_48.png"
        if logo.is_file():
            shutil.copy2(logo, icon_dir / "ungoogled-chromium.png")

        wrapper = bin_dir / "ungoogled-chromium"
        wrapper.write_text(
            "#!/bin/sh\nexec /usr/lib/ungoogled-chromium/chrome --ozone-platform-hint=auto \"$@\"\n",
            encoding="utf-8",
        )
        wrapper.chmod(0o755)
        (bin_dir / "chromium").symlink_to("ungoogled-chromium")

        (desk_dir / "ungoogled-chromium.desktop").write_text(
            "[Desktop Entry]\n"
            "Version=1.0\n"
            "Name=Ungoogled Chromium\n"
            "GenericName=Web Browser\n"
            "Comment=Chromium without Google integration\n"
            "Exec=/usr/bin/ungoogled-chromium %U\n"
            "Terminal=false\n"
            "Type=Application\n"
            "Icon=ungoogled-chromium\n"
            "Categories=Network;WebBrowser;\n"
            "MimeType=text/html;text/xml;application/xhtml+xml;x-scheme-handler/http;x-scheme-handler/https;\n",
            encoding="utf-8",
        )

        deps = list(existing.depends) if (existing and existing.depends) else _default_depends("ungoogled-chromium")
        info = PkgInfo(
            name="ungoogled-chromium",
            version=ver,
            release=rel,
            arch="x86_64",
            libc=existing.libc if existing else "glibc",
            pkgtype="repack",
            description="Ungoogled Chromium web browser (repacked official Linux build)",
            depends=deps,
        )
        pkg_out = tmp / "pkg"
        archive = pack_package(stage, info, pkg_out)
        return db.install_archive(archive, force=force, check_deps=True)


def _repack_steam(
    root: Path,
    db: CruorDB,
    installed: dict[str, PkgInfo],
    *,
    force: bool = False,
    deb_url: str = "",
) -> PkgInfo | None:
    target_url = deb_url or DEFAULT_UPSTREAMS["steam"]
    cache_parent = pick_staging_dir(root)
    with tempfile.TemporaryDirectory(prefix="cruor-repack-steam-", dir=cache_parent) as td:
        tmp = Path(td)
        deb_path = tmp / "steam_latest.deb"
        _http_download(target_url, deb_path)

        sums = _http_get_text(target_url + ".sha256")
        if sums:
            expected_sha = _find_sha256_in_sums(sums, Path(target_url).name) or sums.strip().split()[0]
            _verify_sha256(deb_path, expected_sha, "steam_latest.deb")

        ar_dir = tmp / "ar"
        members = extract_ar_members(deb_path, ar_dir)
        control_member = next((p for n, p in members.items() if n.startswith("control.tar")), None)
        data_member = next((p for n, p in members.items() if n.startswith("data.tar")), None)
        if not control_member or not data_member:
            raise VerificationError("Missing control.tar or data.tar inside steam .deb")

        ver = _parse_deb_version(control_member)
        existing = installed.get("steam")
        if not force and existing is not None and not is_newer_version(ver, "1", existing.version, existing.release):
            return None

        stage = tmp / "stage"
        stage.mkdir(parents=True, exist_ok=True)
        subprocess.run(
            ["tar", "--no-same-owner", "-xf", str(data_member), "-C", str(stage)],
            check=True,
        )
        for junk in (stage / "etc" / "apt", stage / "usr" / "share" / "keyrings"):
            if junk.exists():
                shutil.rmtree(junk)
        old_udev = stage / "lib" / "udev" / "rules.d"
        if old_udev.is_dir():
            new_udev = stage / "usr" / "lib" / "udev" / "rules.d"
            new_udev.mkdir(parents=True, exist_ok=True)
            for rule in old_udev.iterdir():
                shutil.move(str(rule), str(new_udev / rule.name))
            shutil.rmtree(stage / "lib")

        bin_steam = stage / "usr" / "lib" / "steam" / "bin_steam.sh"
        if bin_steam.exists():
            (stage / "usr" / "bin").mkdir(parents=True, exist_ok=True)
            (stage / "usr" / "bin" / "steam").symlink_to("../lib/steam/bin_steam.sh")

        deps = list(existing.depends) if (existing and existing.depends) else _default_depends("steam")
        info = PkgInfo(
            name="steam",
            version=ver,
            release="1",
            arch="x86_64",
            libc=existing.libc if existing else "glibc",
            pkgtype="repack",
            description="Valve Steam digital distribution client (local upstream repack)",
            depends=deps,
        )
        pkg_out = tmp / "pkg"
        archive = pack_package(stage, info, pkg_out)
        return db.install_archive(archive, force=force, check_deps=True)


def _repack_firefox(
    root: Path,
    db: CruorDB,
    installed: dict[str, PkgInfo],
    *,
    force: bool = False,
    dl_url: str = "",
) -> PkgInfo | None:
    target = dl_url or DEFAULT_UPSTREAMS["firefox"]
    req = urllib.request.Request(target, method="HEAD", headers={"User-Agent": "cruor-pkg/0.3"})
    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            final_url = resp.geturl()
    except (urllib.error.URLError, urllib.error.HTTPError, OSError):
        final_url = target

    fname = final_url.rstrip("/").rsplit("/", 1)[-1]
    ver = ""
    if fname.startswith("firefox-") and ".tar." in fname:
        ver = fname.removeprefix("firefox-").split(".tar.", 1)[0]
    existing = installed.get("firefox")
    if ver and not force and existing is not None and not is_newer_version(ver, "1", existing.version, existing.release):
        return None

    cache_parent = pick_staging_dir(root)
    with tempfile.TemporaryDirectory(prefix="cruor-repack-ff-", dir=cache_parent) as td:
        tmp = Path(td)
        tarball = tmp / (fname if ".tar." in fname else "firefox.tar.xz")
        _http_download(final_url, tarball)

        if ver and "mozilla" in final_url:
            sums = _http_get_text(f"https://releases.mozilla.org/pub/firefox/releases/{ver}/SHA256SUMS")
            if sums:
                expected_sha = _find_sha256_in_sums(sums, fname)
                if expected_sha:
                    _verify_sha256(tarball, expected_sha, fname)
        elif "/" in final_url:
            sums = _http_get_text(final_url.rsplit("/", 1)[0] + "/SHA256SUMS")
            if sums:
                expected_sha = _find_sha256_in_sums(sums, fname)
                if expected_sha:
                    _verify_sha256(tarball, expected_sha, fname)

        if not ver:
            app_ini = subprocess.run(
                ["tar", "-xO", "-f", str(tarball), "firefox/application.ini"],
                capture_output=True, text=True, check=False,
            ).stdout
            for line in app_ini.splitlines():
                if line.startswith("Version="):
                    ver = line.split("=", 1)[1].strip()
                    break
        if not ver:
            ver = "latest"
        if not force and existing is not None and not is_newer_version(ver, "1", existing.version, existing.release):
            return None

        stage = tmp / "stage"
        app_dir = stage / "usr" / "lib" / "firefox"
        bin_dir = stage / "usr" / "bin"
        desk_dir = stage / "usr" / "share" / "applications"
        icon_dir = stage / "usr" / "share" / "icons" / "hicolor" / "128x128" / "apps"
        for d in (app_dir, bin_dir, desk_dir, icon_dir):
            d.mkdir(parents=True, exist_ok=True)

        subprocess.run(
            ["tar", "--no-same-owner", "--strip-components=1", "-xf", str(tarball), "-C", str(app_dir)],
            check=True,
        )
        for exe in ("firefox", "firefox-bin"):
            p = app_dir / exe
            if p.is_file():
                p.chmod(0o755)
        logo = app_dir / "browser" / "chrome" / "icons" / "default" / "default128.png"
        if logo.is_file():
            shutil.copy2(logo, icon_dir / "firefox.png")

        wrapper = bin_dir / "firefox"
        wrapper.write_text(
            "#!/bin/sh\nif [ -n \"${WAYLAND_DISPLAY:-}\" ] && [ -z \"${MOZ_ENABLE_WAYLAND:-}\" ]; then\n"
            "    export MOZ_ENABLE_WAYLAND=1\nfi\nexec /usr/lib/firefox/firefox \"$@\"\n",
            encoding="utf-8",
        )
        wrapper.chmod(0o755)
        (desk_dir / "firefox.desktop").write_text(
            "[Desktop Entry]\nVersion=1.0\nName=Firefox\nGenericName=Web Browser\n"
            "Comment=Browse the Web\nExec=/usr/bin/firefox %u\nTerminal=false\n"
            "Type=Application\nIcon=firefox\nCategories=Network;WebBrowser;\n"
            "MimeType=text/html;text/xml;application/xhtml+xml;x-scheme-handler/http;x-scheme-handler/https;\n",
            encoding="utf-8",
        )

        deps = list(existing.depends) if (existing and existing.depends) else _default_depends("firefox")
        info = PkgInfo(
            name="firefox",
            version=ver,
            release="1",
            arch="x86_64",
            libc=existing.libc if existing else "glibc",
            pkgtype="repack",
            description="Mozilla Firefox web browser (local upstream repack)",
            depends=deps,
        )
        pkg_out = tmp / "pkg"
        archive = pack_package(stage, info, pkg_out)
        return db.install_archive(archive, force=force, check_deps=True)


def sync_upstream_packages(
    targets: list[str] | None,
    root: Path,
    *,
    force: bool = False,
    url_overrides: dict[str, str] | None = None,
) -> list[tuple[str, str, PkgInfo | None]]:
    """Check and locally repack latest upstream binaries into root."""
    db = CruorDB(root)
    installed = db.list_installed()
    overrides = url_overrides or {}

    if targets:
        requested = list(dict.fromkeys(targets))
    else:
        requested = [name for name in DEFAULT_UPSTREAMS if name in installed]

    results: list[tuple[str, str, PkgInfo | None]] = []
    for name in requested:
        if name == "ungoogled-chromium":
            res = _repack_ungoogled_chromium(
                root, db, installed, force=force, api_url=overrides.get(name, "")
            )
            results.append((name, "updated" if res else "up-to-date", res))
        elif name == "firefox":
            res = _repack_firefox(
                root, db, installed, force=force, dl_url=overrides.get(name, "")
            )
            results.append((name, "updated" if res else "up-to-date", res))
        elif name == "steam":
            res = _repack_steam(
                root, db, installed, force=force, deb_url=overrides.get(name, "")
            )
            results.append((name, "updated" if res else "up-to-date", res))
        else:
            raise VerificationError(
                f"No client-side upstream repacker for {name!r} (supported: {', '.join(DEFAULT_UPSTREAMS)})"
            )
    return results
