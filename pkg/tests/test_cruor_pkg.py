"""Unit and integration tests for cruor_pkg."""

from __future__ import annotations

import os
import shutil
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from cruor_pkg.archive import inspect_package, pack_package
from cruor_pkg.builder import build_recipe
from cruor_pkg.cli import build_parser
from cruor_pkg.db import CruorDB
from cruor_pkg.models import (
    DependencyError,
    FileEntry,
    PackageConflictError,
    PkgInfo,
    VerificationError,
    validate_relpath,
)
from cruor_pkg.repack import extract_ar_members, is_newer_version, sync_upstream_packages
from cruor_pkg.repo import build_index, install_packages, upgrade_packages
from cruor_pkg.resolver import resolve_install_order


class CruorPkgTestCase(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = Path(tempfile.mkdtemp(prefix="cruor-pkg-test-"))

    def tearDown(self) -> None:
        shutil.rmtree(self.tmp, ignore_errors=True)

    def test_validate_relpath_blocks_traversal_and_cruor_dir(self) -> None:
        self.assertEqual(validate_relpath("./usr/bin/foo"), "usr/bin/foo")
        with self.assertRaises(VerificationError):
            validate_relpath("../etc/passwd")
        with self.assertRaises(VerificationError):
            validate_relpath(".cruor/PKGINFO")

    def test_pack_inspect_install_upgrade_verify_remove(self) -> None:
        stage1 = self.tmp / "stage1"
        (stage1 / "usr" / "bin").mkdir(parents=True)
        (stage1 / "usr" / "lib").mkdir(parents=True)
        (stage1 / "usr" / "bin" / "hello").write_text("#!/bin/sh\necho v1\n", encoding="utf-8")
        (stage1 / "usr" / "bin" / "hello").chmod(0o444)
        (stage1 / "usr" / "bin" / "oldonly").write_text("legacy", encoding="utf-8")
        (stage1 / "usr" / "lib" / "libdemo.so.1").write_text("elf1", encoding="utf-8")
        (stage1 / "usr" / "lib" / "libdemo.so").symlink_to("libdemo.so.1")

        repo = self.tmp / "repo"
        info1 = PkgInfo(name="demo", version="1.0", release="1", description="Demo pkg")
        arch1 = pack_package(stage1, info1, repo)
        self.assertTrue(arch1.is_file())

        inspected = inspect_package(arch1)
        self.assertEqual(inspected.pkginfo.name, "demo")
        self.assertGreater(inspected.pkginfo.size, 0)
        paths = {f.relpath: f for f in inspected.files}
        self.assertEqual(paths["usr/lib/libdemo.so"].ftype, "l")
        self.assertEqual(paths["usr/lib/libdemo.so"].link_target, "libdemo.so.1")

        # Prepare usrmerge symlink inside root to confirm --keep-directory-symlink preserves it!
        root = self.tmp / "rootfs"
        (root / "usr" / "lib").mkdir(parents=True)
        (root / "lib").symlink_to("usr/lib")

        # Also test a package placing a file inside lib/ doesn't destroy the directory symlink
        stage_lib = self.tmp / "stage_lib"
        (stage_lib / "lib").mkdir(parents=True)
        (stage_lib / "lib" / "dummy.so").write_text("so", encoding="utf-8")
        arch_lib = pack_package(stage_lib, PkgInfo(name="libtest", version="1.0"), repo)

        db = CruorDB(root)
        db.install_archive(arch1)
        db.install_archive(arch_lib)
        self.assertTrue((root / "lib").is_symlink())
        self.assertTrue((root / "usr" / "lib" / "dummy.so").is_file())
        self.assertEqual(db.verify_package(), [])

        # Tamper with a file and ensure verify_package detects it (file is 0444)
        hello_path = root / "usr" / "bin" / "hello"
        hello_path.chmod(0o644)
        hello_path.write_text("tampered", encoding="utf-8")
        hello_path.chmod(0o444)
        issues = db.verify_package("demo")
        self.assertEqual(len(issues), 1)
        self.assertIn("SHA-256 mismatch", issues[0])

        # Upgrade demo -> 2.0 (oldonly removed, hello updated)
        stage2 = self.tmp / "stage2"
        (stage2 / "usr" / "bin").mkdir(parents=True)
        (stage2 / "usr" / "bin" / "hello").write_text("#!/bin/sh\necho v2\n", encoding="utf-8")
        (stage2 / "usr" / "bin" / "hello").chmod(0o755)
        arch2 = pack_package(stage2, PkgInfo(name="demo", version="2.0", release="1"), repo)
        db.install_archive(arch2)

        self.assertFalse((root / "usr" / "bin" / "oldonly").exists())
        self.assertIn("v2", (root / "usr" / "bin" / "hello").read_text(encoding="utf-8"))
        self.assertEqual(db.verify_package(), [])

        # Remove demo
        db.remove_package("demo")
        self.assertNotIn("demo", db.list_installed())
        self.assertFalse((root / "usr" / "bin" / "hello").exists())

    def test_file_conflict_and_reverse_deps(self) -> None:
        repo = self.tmp / "repo"
        root = self.tmp / "root"

        s_a = self.tmp / "a"
        (s_a / "usr" / "bin").mkdir(parents=True)
        (s_a / "usr" / "bin" / "shared").write_text("a", encoding="utf-8")
        p_a = pack_package(s_a, PkgInfo(name="pkg-a", version="1.0"), repo)

        s_b = self.tmp / "b"
        (s_b / "usr" / "bin").mkdir(parents=True)
        (s_b / "usr" / "bin" / "shared").write_text("b", encoding="utf-8")
        p_b = pack_package(s_b, PkgInfo(name="pkg-b", version="1.0"), repo)

        s_c = self.tmp / "c"
        (s_c / "usr" / "bin").mkdir(parents=True)
        (s_c / "usr" / "bin" / "app").write_text("c", encoding="utf-8")
        p_c = pack_package(s_c, PkgInfo(name="pkg-c", version="1.0", depends=["pkg-a"]), repo)

        db = CruorDB(root)
        db.install_archive(p_a)
        with self.assertRaises(PackageConflictError):
            db.install_archive(p_b)

        db.install_archive(p_c)
        with self.assertRaises(DependencyError):
            db.remove_package("pkg-a")

        db.remove_package("pkg-c")
        db.remove_package("pkg-a")
        self.assertEqual(db.list_installed(), {})

    def test_repo_index_and_dependency_resolution(self) -> None:
        repo = self.tmp / "repo"
        root = self.tmp / "root"

        for name, deps in (("base", []), ("libfoo", ["base"]), ("app", ["libfoo", "base"])):
            st = self.tmp / f"s-{name}"
            (st / "usr" / "share" / name).mkdir(parents=True)
            (st / "usr" / "share" / name / "tag").write_text(name, encoding="utf-8")
            pack_package(st, PkgInfo(name=name, version="1.0", depends=deps), repo)

        idx = build_index(repo)
        self.assertTrue(idx.is_file())

        installed = install_packages(["app"], root, repo)
        self.assertEqual([p.name for p in installed], ["base", "libfoo", "app"])
        self.assertEqual(CruorDB(root).verify_package(), [])

        # Cycle detection test
        avail = {
            "x": PkgInfo(name="x", version="1", depends=["y"]),
            "y": PkgInfo(name="y", version="1", depends=["x"]),
        }
        with self.assertRaises(DependencyError):
            resolve_install_order(["x"], avail, {})

    def test_recipe_builder_source_multilib_and_repack(self) -> None:
        # Create an isolated temporary project tree so real repo is untouched
        proj = self.tmp / "proj"
        for sub in ("profiles", "recipes/01-base/hello", "recipes/05-repack/binwrap"):
            (proj / sub).mkdir(parents=True)
        (proj / "cruor").write_text("#!/bin/sh\n", encoding="utf-8")

        real_proj = Path(__file__).resolve().parents[2]
        for env_name in ("common.env", "glibc-x86_64.env", "musl-x86_64.env"):
            shutil.copy2(real_proj / "profiles" / env_name, proj / "profiles" / env_name)

        (proj / "recipes" / "01-base" / "hello" / "payload.txt").write_text("hi", encoding="utf-8")
        (proj / "recipes" / "01-base" / "hello" / "recipe.sh").write_text(
            """
pkgname="hello"
pkgver="1.2"
pkgrel="1"
pkgdesc="Test source recipe with multilib"
pkgtype="source"
libc_support="glibc musl"
multilib="yes"
source="payload.txt"
sha256="SKIP"

build() {
    echo "built-$CRUOR_LIBC" > built.txt
}

package() {
    install -Dm644 built.txt "$PKGDIR/usr/share/hello/built.txt"
    install -Dm644 built.txt "$PKGDIR/usr/share/info/dir"
}

build_32() {
    echo "built32-$CFLAGS_32" > built32.txt
}

package_32() {
    install -Dm644 built32.txt "$PKGDIR/usr/lib32/hello32.txt"
}
""",
            encoding="utf-8",
        )

        built_glibc = build_recipe("hello", project_root=proj, libc="glibc")
        self.assertEqual(len(built_glibc), 2)
        names_glibc = {inspect_package(p).pkginfo.name for p in built_glibc}
        self.assertEqual(names_glibc, {"hello", "hello-32bit"})
        main_pkg = [p for p in built_glibc if inspect_package(p).pkginfo.name == "hello"][0]
        self.assertFalse(any(f.relpath == "usr/share/info/dir" for f in inspect_package(main_pkg).files))

        built_musl = build_recipe("hello", project_root=proj, libc="musl")
        self.assertEqual(len(built_musl), 1)
        self.assertEqual(inspect_package(built_musl[0]).pkginfo.name, "hello")
        self.assertEqual(inspect_package(built_musl[0]).pkginfo.libc, "musl")

        # Repack recipe test (should skip build() even if absent)
        (proj / "recipes" / "05-repack" / "binwrap" / "app.bin").write_text("BIN", encoding="utf-8")
        (proj / "recipes" / "05-repack" / "binwrap" / "recipe.sh").write_text(
            """
pkgname="binwrap"
pkgver="9.0"
pkgrel="1"
pkgdesc="Test repack recipe"
pkgtype="repack"
libc_support="glibc"
source="app.bin"
sha256="SKIP"

package() {
    install -Dm755 "$SRCDIR/app.bin" "$PKGDIR/usr/bin/app.bin"
}
""",
            encoding="utf-8",
        )
        built_repack = build_recipe("binwrap", project_root=proj, libc="glibc")
        self.assertEqual(len(built_repack), 1)
        self.assertEqual(inspect_package(built_repack[0]).pkginfo.pkgtype, "repack")

    def test_large_payload_trailing_tar_padding(self) -> None:
        """Ensure multi-block archives (>1 MiB) inspect and extract without zstd SIGPIPE."""
        stage = self.tmp / "bigstage"
        (stage / "usr" / "share").mkdir(parents=True)
        for i in range(400):
            (stage / "usr" / "share" / f"f{i:03d}.bin").write_bytes(os.urandom(4096))

        repo = self.tmp / "repo"
        arch = pack_package(stage, PkgInfo(name="bigpkg", version="1.0"), repo)
        inspected = inspect_package(arch)
        self.assertEqual(len(inspected.files), 402)

        root = self.tmp / "bigroot"
        db = CruorDB(root)
        db.install_archive(arch)
        self.assertEqual(db.verify_package("bigpkg"), [])

    def test_cli_passthrough_flags(self) -> None:
        parser = build_parser()
        args, unknown = parser.parse_known_args(["stage0", "--until", "04-glibc-p1"])
        self.assertEqual(args.cmd, "stage0")
        self.assertEqual(unknown, ["--until", "04-glibc-p1"])
        args2, unknown2 = parser.parse_known_args(["mkiso", "--out", "/tmp/test.iso"])
        self.assertEqual(args2.cmd, "mkiso")
        self.assertEqual(unknown2, ["--out", "/tmp/test.iso"])

    def test_remote_http_repo_install_and_tamper_rejection(self) -> None:
        import http.server
        import threading

        repo = self.tmp / "http_repo"
        root = self.tmp / "http_root"
        st = self.tmp / "s-net"
        (st / "usr" / "bin").mkdir(parents=True)
        (st / "usr" / "bin" / "nettool").write_text("#!/bin/sh\necho ok\n", encoding="utf-8")
        (st / "usr" / "bin" / "nettool").chmod(0o755)
        arch = pack_package(st, PkgInfo(name="nettool", version="1.0", depends=[]), repo)
        build_index(repo)

        class QuietHandler(http.server.SimpleHTTPRequestHandler):
            def __init__(self, *args, **kwargs):
                super().__init__(*args, directory=str(repo), **kwargs)
            def log_message(self, format, *args):  # noqa: A002
                pass

        server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), QuietHandler)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            port = server.server_address[1]
            url = f"http://127.0.0.1:{port}"
            installed = install_packages(["nettool"], root, url)
            self.assertEqual([p.name for p in installed], ["nettool"])
            self.assertEqual(CruorDB(root).verify_package("nettool"), [])

            # Tamper archive on server without updating INDEX.json -> SHA-256 rejection
            arch.write_bytes(b"corrupted")
            with self.assertRaises(VerificationError):
                install_packages(["nettool"], self.tmp / "bad_root", url)
        finally:
            server.shutdown()
            server.server_close()

    def test_upgrade_packages_and_sync_upstream(self) -> None:
        import http.server
        import io
        import json
        import subprocess
        import tarfile
        import threading

        repo = self.tmp / "upg_repo"
        root = self.tmp / "upg_root"

        # 1. Install v1.0 of a base lib and v200.0 (locally newer) of ungoogled-chromium
        st_lib = self.tmp / "s-lib"
        (st_lib / "usr" / "bin").mkdir(parents=True)
        (st_lib / "usr" / "bin" / "tool").write_text("v1\n", encoding="utf-8")
        a1 = pack_package(st_lib, PkgInfo(name="tool", version="1.0", release="1"), repo)

        db = CruorDB(root)
        db.install_archive(a1)

        # Repo gets tool 1.1
        (st_lib / "usr" / "bin" / "tool").write_text("v11\n", encoding="utf-8")
        pack_package(st_lib, PkgInfo(name="tool", version="1.1", release="1"), repo)
        a1.unlink()
        build_index(repo)

        self.assertTrue(is_newer_version("159.0.8154.112", "1", "159.0.8154.58", "2"))
        self.assertFalse(is_newer_version("159.0.8154.58", "2", "159.0.8154.112", "1"))

        upgraded = upgrade_packages(None, root, repo)
        self.assertEqual([p.name for p in upgraded], ["tool"])
        self.assertEqual(db.list_installed()["tool"].full_version, "1.1-1")

        # 2. Mock upstream HTTP payloads for ungoogled-chromium & steam
        srv_dir = self.tmp / "upstream_srv"
        srv_dir.mkdir(parents=True)

        # Build mock ungoogled-chromium tar.xz
        uc_src = self.tmp / "uc-src" / "ungoogled-chromium-160.0.1-1-x86_64_linux"
        uc_src.mkdir(parents=True)
        for fn in ("chrome", "chrome_crashpad_handler", "chrome-wrapper", "product_logo_48.png"):
            p = uc_src / fn
            p.write_text(f"payload-{fn}\n", encoding="utf-8")
        uc_txz = srv_dir / "ungoogled-chromium-160.0.1-1-x86_64_linux.tar.xz"
        subprocess.run(
            ["tar", "-cJf", str(uc_txz), "-C", str(self.tmp / "uc-src"), uc_src.name],
            check=True,
        )

        # Build mock steam_latest.deb (ar archive containing control.tar.gz + data.tar.gz)
        ctl_buf = io.BytesIO()
        with tarfile.open(fileobj=ctl_buf, mode="w:gz") as tf:
            ctl_bytes = b"Package: steam-launcher\nVersion: 1.0.0.99\nArchitecture: all\n"
            ti = tarfile.TarInfo("./control")
            ti.size = len(ctl_bytes)
            tf.addfile(ti, io.BytesIO(ctl_bytes))

        data_buf = io.BytesIO()
        with tarfile.open(fileobj=data_buf, mode="w:gz") as tf:
            script = b"#!/bin/sh\necho steam-99\n"
            ti = tarfile.TarInfo("./usr/lib/steam/bin_steam.sh")
            ti.mode = 0o755
            ti.size = len(script)
            tf.addfile(ti, io.BytesIO(script))

        def ar_member(name: str, data: bytes) -> bytes:
            hdr = f"{name:<16}{0:<12}{0:<6}{0:<6}{100644:<8}{len(data):<10}`\n".encode("ascii")
            pad = b"\n" if len(data) % 2 == 1 else b""
            return hdr + data + pad

        deb_bytes = b"!<arch>\n" + ar_member("control.tar.gz", ctl_buf.getvalue()) + ar_member("data.tar.gz", data_buf.getvalue())
        (srv_dir / "steam_latest.deb").write_bytes(deb_bytes)
        ar_test_dir = self.tmp / "ar_test"
        parsed = extract_ar_members(srv_dir / "steam_latest.deb", ar_test_dir)
        self.assertIn("control.tar.gz", parsed)
        self.assertIn("data.tar.gz", parsed)

        class QuietHandler(http.server.SimpleHTTPRequestHandler):
            def __init__(self, *args, **kwargs):
                super().__init__(*args, directory=str(srv_dir), **kwargs)
            def log_message(self, format, *args):  # noqa: A002
                pass

        server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), QuietHandler)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            port = server.server_address[1]
            (srv_dir / "uc_latest.json").write_text(
                json.dumps(
                    {
                        "tag_name": "160.0.1-1",
                        "assets": [
                            {
                                "name": uc_txz.name,
                                "browser_download_url": f"http://127.0.0.1:{port}/{uc_txz.name}",
                            }
                        ],
                    }
                ),
                encoding="utf-8",
            )
            # Install mock base packages satisfied by empty meta packages so check_deps passes
            for dep in ("glibc", "gcc-libs", "glib", "nspr", "nss", "at-spi2-core", "dbus",
                        "cups", "expat", "libxcb", "libxkbcommon", "alsa-lib", "mesa", "libx11",
                        "libxext", "cairo", "pango", "eudev", "libxcomposite", "libxdamage",
                        "libxfixes", "libxrandr", "dejavu-fonts"):
                st_d = self.tmp / f"dep-{dep}"
                (st_d / "usr" / "share" / dep).mkdir(parents=True)
                (st_d / "usr" / "share" / dep / "x").write_text("1", encoding="utf-8")
                db.install_archive(pack_package(st_d, PkgInfo(name=dep, version="1.0", pkgtype="meta"), self.tmp / "deprepo"))

            res = sync_upstream_packages(
                ["ungoogled-chromium"],
                root,
                url_overrides={"ungoogled-chromium": f"http://127.0.0.1:{port}/uc_latest.json"},
            )
            self.assertEqual(res[0][1], "updated")
            self.assertEqual(db.list_installed()["ungoogled-chromium"].full_version, "160.0.1-1")
            self.assertTrue((root / "usr" / "bin" / "ungoogled-chromium").is_file())
            self.assertTrue((root / "usr" / "bin" / "chromium").is_symlink())
            self.assertEqual(db.verify_package("ungoogled-chromium"), [])

            # Second sync skips download because installed version == upstream
            res2 = sync_upstream_packages(
                ["ungoogled-chromium"],
                root,
                url_overrides={"ungoogled-chromium": f"http://127.0.0.1:{port}/uc_latest.json"},
            )
            self.assertEqual(res2[0][1], "up-to-date")

            # Seed steam deps via --nodeps equivalent or empty meta pkg; test _repack_steam directly with dummy existing entry
            from cruor_pkg.repack import _repack_firefox, _repack_steam
            st_s = self.tmp / "s-old"
            (st_s / "usr" / "lib" / "steam").mkdir(parents=True)
            (st_s / "usr" / "lib" / "steam" / "bin_steam.sh").write_text("old\n", encoding="utf-8")
            old_steam = pack_package(st_s, PkgInfo(name="steam", version="1.0.0.80", depends=["glibc"]), self.tmp / "deprepo")
            db.install_archive(old_steam)
            res_steam = _repack_steam(root, db, db.list_installed(), deb_url=f"http://127.0.0.1:{port}/steam_latest.deb")
            self.assertIsNotNone(res_steam)
            self.assertEqual(res_steam.full_version, "1.0.0.99-1")
            self.assertTrue((root / "usr" / "bin" / "steam").is_symlink())
            self.assertEqual(db.verify_package("steam"), [])

            # Mock Firefox tar.xz upstream repack
            ff_src = self.tmp / "ff-src" / "firefox"
            (ff_src / "browser" / "chrome" / "icons" / "default").mkdir(parents=True)
            (ff_src / "firefox").write_text("#!/bin/sh\necho ff\n", encoding="utf-8")
            (ff_src / "firefox-bin").write_text("elf", encoding="utf-8")
            (ff_src / "application.ini").write_text("[App]\nVersion=163.0.1\n", encoding="utf-8")
            (ff_src / "browser" / "chrome" / "icons" / "default" / "default128.png").write_bytes(b"png")
            ff_txz = srv_dir / "firefox-163.0.1.tar.xz"
            subprocess.run(
                ["tar", "-cJf", str(ff_txz), "-C", str(self.tmp / "ff-src"), "firefox"],
                check=True,
            )
            st_f = self.tmp / "f-old"
            (st_f / "usr" / "bin").mkdir(parents=True)
            (st_f / "usr" / "bin" / "firefox").write_text("old", encoding="utf-8")
            old_ff = pack_package(st_f, PkgInfo(name="firefox", version="162.0.2", depends=["glibc"]), self.tmp / "deprepo")
            db.install_archive(old_ff)
            res_ff = _repack_firefox(root, db, db.list_installed(), dl_url=f"http://127.0.0.1:{port}/{ff_txz.name}")
            self.assertIsNotNone(res_ff)
            self.assertEqual(res_ff.full_version, "163.0.1-1")
            self.assertTrue((root / "usr" / "bin" / "firefox").is_file())
            self.assertTrue((root / "usr" / "share" / "applications" / "firefox.desktop").is_file())
            self.assertEqual(db.verify_package("firefox"), [])
            # Same version again -> skipped
            self.assertIsNone(_repack_firefox(root, db, db.list_installed(), dl_url=f"http://127.0.0.1:{port}/{ff_txz.name}"))
        finally:
            server.shutdown()
            server.server_close()

    def test_suid_mode_preserved_and_cruor_aur_export(self) -> None:
        import importlib.util
        import stat
        from cruor_pkg.archive import pack_package
        from cruor_pkg.db import CruorDB
        from cruor_pkg.models import PkgInfo

        st_suid = self.tmp / "suid-stage"
        (st_suid / "usr" / "bin").mkdir(parents=True)
        doas_bin = st_suid / "usr" / "bin" / "mockdoas"
        doas_bin.write_bytes(b"#!/bin/sh\necho ok\n")
        os.chmod(doas_bin, 0o4755)
        pkg_path = pack_package(st_suid, PkgInfo(name="mockdoas", version="1.0", depends=[]), self.tmp / "repo")
        root = self.tmp / "suid-root"
        CruorDB(root).install_archive(pkg_path, check_deps=False)
        mode = stat.S_IMODE(os.lstat(root / "usr" / "bin" / "mockdoas").st_mode)
        self.assertEqual(mode, 0o4755)

        from importlib.machinery import SourceFileLoader
        aur_path = Path(__file__).resolve().parents[2] / "recipes" / "05-repack" / "cruor-aur" / "cruor-aur"
        loader = SourceFileLoader("cruor_aur", str(aur_path))
        spec = importlib.util.spec_from_loader("cruor_aur", loader)
        assert spec
        mod = importlib.util.module_from_spec(spec)
        loader.exec_module(mod)

        arch_root = self.tmp / "arch-root"
        (arch_root / "usr" / "bin").mkdir(parents=True)
        (arch_root / "usr" / "share" / "applications").mkdir(parents=True)
        app_bin = arch_root / "usr" / "bin" / "custom-aur-app"
        app_bin.write_text("#!/bin/sh\n", encoding="utf-8")
        os.chmod(app_bin, 0o755)
        (arch_root / "usr" / "share" / "applications" / "custom.desktop").write_text(
            "[Desktop Entry]\nName=Custom AUR App\nExec=custom-aur-app %U\nType=Application\n",
            encoding="utf-8",
        )
        out_bin = self.tmp / "local-bin"
        out_app = self.tmp / "local-apps"
        bins, apps = mod.export_desktop(root=arch_root, bin_dir=out_bin, app_dir=out_app)
        self.assertEqual(bins, 1)
        self.assertEqual(apps, 1)
        self.assertIn("/usr/bin/cruor-aur run -- /usr/bin/custom-aur-app", (out_bin / "custom-aur-app").read_text())
        desktop_txt = (out_app / "cruor-aur-custom.desktop").read_text()
        self.assertIn("Exec=/usr/bin/cruor-aur run -- custom-aur-app", desktop_txt)
        self.assertNotIn("%U", desktop_txt)

    def test_cruor_world_autoremove_and_apply(self) -> None:
        from cruor_pkg.archive import pack_package
        from cruor_pkg.db import CruorDB, add_to_world, read_world, remove_from_world, write_world
        from cruor_pkg.models import PkgInfo
        from cruor_pkg.repo import build_index

        repo = self.tmp / "wrepo"
        for name, deps in [("liba", []), ("liborphan", []), ("app", ["liba"])]:
            st = self.tmp / f"st-{name}"
            (st / "usr" / "bin").mkdir(parents=True)
            (st / "usr" / "bin" / name).write_text(f"#{name}\n", encoding="utf-8")
            pack_package(st, PkgInfo(name=name, version="1.0", depends=deps), repo)
        build_index(repo)

        root = self.tmp / "wroot"
        db = CruorDB(root)
        for name in ("liba", "liborphan", "app"):
            arc = next(repo.glob(f"{name}-*.cruor.tar.zst"))
            db.install_archive(arc, check_deps=False)

        write_world(root, ["app"])
        self.assertEqual(read_world(root), ["app"])
        self.assertEqual(db.find_orphans(read_world(root)), ["liborphan"])
        removed = db.autoremove_orphans(read_world(root))
        self.assertEqual([r.name for r in removed], ["liborphan"])
        self.assertNotIn("liborphan", db.list_installed())
        self.assertIn("liba", db.list_installed())
        add_to_world(root, ["liborphan"])
        remove_from_world(root, ["app"])
        self.assertEqual(read_world(root), ["liborphan"])

    def test_conffiles_cruornew_and_mode_verify(self) -> None:
        repo = self.tmp / "crepo"
        root = self.tmp / "croot"
        db = CruorDB(root)

        s1 = self.tmp / "cfg1"
        (s1 / "etc").mkdir(parents=True)
        (s1 / "usr" / "bin").mkdir(parents=True)
        (s1 / "etc" / "app.conf").write_text("mode=default\n", encoding="utf-8")
        (s1 / "usr" / "bin" / "suidtool").write_text("#!/bin/sh\n", encoding="utf-8")
        os.chmod(s1 / "usr" / "bin" / "suidtool", 0o4755)
        a1 = pack_package(
            s1,
            PkgInfo(name="cfgpkg", version="1.0", conffiles=["etc/app.conf"]),
            repo,
        )
        db.install_archive(a1)
        self.assertEqual(db.verify_package("cfgpkg"), [])

        # Modify conffile as user; non-strict verify ignores SHA change, mode tamper fails
        (root / "etc" / "app.conf").write_text("mode=custom\n", encoding="utf-8")
        self.assertEqual(db.verify_package("cfgpkg"), [])
        self.assertTrue(any("SHA-256 mismatch" in x for x in db.verify_package("cfgpkg", strict=True)))

        os.chmod(root / "usr" / "bin" / "suidtool", 0o0755)
        self.assertTrue(any("mode mismatch" in x for x in db.verify_package("cfgpkg")))
        os.chmod(root / "usr" / "bin" / "suidtool", 0o4755)

        # Upgrade with new upstream conffile -> preserves user file and writes .cruornew
        s2 = self.tmp / "cfg2"
        (s2 / "etc").mkdir(parents=True)
        (s2 / "usr" / "bin").mkdir(parents=True)
        (s2 / "etc" / "app.conf").write_text("mode=v2\n", encoding="utf-8")
        (s2 / "usr" / "bin" / "suidtool").write_text("#!/bin/sh\n#v2\n", encoding="utf-8")
        os.chmod(s2 / "usr" / "bin" / "suidtool", 0o4755)
        a2 = pack_package(
            s2,
            PkgInfo(name="cfgpkg", version="2.0", conffiles=["etc/app.conf"]),
            repo,
        )
        db.install_archive(a2)
        self.assertEqual((root / "etc" / "app.conf").read_text(encoding="utf-8"), "mode=custom\n")
        self.assertEqual((root / "etc" / "app.conf.cruornew").read_text(encoding="utf-8"), "mode=v2\n")
        self.assertIn("etc/app.conf.cruornew", db.last_cruornew)

        # Unmodified conffile gets replaced cleanly without .cruornew
        (root / "etc" / "app.conf.cruornew").unlink()
        (root / "etc" / "app.conf").write_text("mode=v2\n", encoding="utf-8")
        s3 = self.tmp / "cfg3"
        (s3 / "etc").mkdir(parents=True)
        (s3 / "etc" / "app.conf").write_text("mode=v3\n", encoding="utf-8")
        a3 = pack_package(s3, PkgInfo(name="cfgpkg", version="3.0", conffiles=["etc/app.conf"]), repo)
        db.install_archive(a3)
        self.assertEqual((root / "etc" / "app.conf").read_text(encoding="utf-8"), "mode=v3\n")
        self.assertFalse((root / "etc" / "app.conf.cruornew").exists())

    def test_usrmerge_conflicts_and_hardlinks_and_versions(self) -> None:
        from cruor_pkg.repack import compare_versions
        from cruor_pkg.repo import load_index

        self.assertLess(compare_versions("1.0rc1", "1", "1.0", "1"), 0)
        self.assertLess(compare_versions("1.0alpha1", "1", "1.0beta1", "1"), 0)
        self.assertLess(compare_versions("1.0beta1", "1", "1.0rc1", "1"), 0)
        self.assertGreater(compare_versions("1:1.0", "1", "9.9", "1"), 0)
        self.assertGreater(compare_versions("1.10", "1", "1.9", "1"), 0)

        repo = self.tmp / "vrepo"
        st1 = self.tmp / "v1"
        (st1 / "lib").mkdir(parents=True)
        (st1 / "lib" / "shared.so").write_text("1", encoding="utf-8")
        p1 = pack_package(st1, PkgInfo(name="u1", version="1.9"), repo)
        pack_package(st1, PkgInfo(name="u1", version="1.10"), repo)

        idx = load_index(repo)
        self.assertEqual(idx["u1"][0].version, "1.10")

        st2 = self.tmp / "v2"
        (st2 / "usr" / "lib").mkdir(parents=True)
        (st2 / "usr" / "lib" / "shared.so").write_text("2", encoding="utf-8")
        p2 = pack_package(st2, PkgInfo(name="u2", version="1.0"), repo)

        st3 = self.tmp / "v3"
        (st3 / "usr" / "lib" / "shared.so").mkdir(parents=True)
        (st3 / "usr" / "lib" / "shared.so" / "inside").write_text("3", encoding="utf-8")
        p3 = pack_package(st3, PkgInfo(name="u3", version="1.0"), repo)

        root = self.tmp / "uroot"
        (root / "usr" / "lib").mkdir(parents=True)
        (root / "lib").symlink_to("usr/lib")
        db = CruorDB(root)
        db.install_archive(p1)
        with self.assertRaises(PackageConflictError):
            db.install_archive(p2)
        with self.assertRaises(PackageConflictError):
            db.install_archive(p3)

        # Forward-referenced hardlink extraction
        import io
        import subprocess
        import tarfile

        hl_tar = self.tmp / "hl.tar"
        with tarfile.open(hl_tar, "w") as tf:
            pi = PkgInfo(name="hlpkg", version="1.0").to_pkginfo_text().encode()
            ti = tarfile.TarInfo(".cruor/PKGINFO")
            ti.size = len(pi)
            tf.addfile(ti, io.BytesIO(pi))

            fl = (
                "f\t0644\t-\t3\t\tusr/share/target.txt\n"
                "f\t0644\t-\t3\t\tusr/share/aaa-link.txt\n"
            ).encode()
            ti2 = tarfile.TarInfo(".cruor/FILES")
            ti2.size = len(fl)
            tf.addfile(ti2, io.BytesIO(fl))

            lnk = tarfile.TarInfo("usr/share/aaa-link.txt")
            lnk.type = tarfile.LNKTYPE
            lnk.linkname = "usr/share/target.txt"
            tf.addfile(lnk)

            data = b"abc"
            td = tarfile.TarInfo("usr/share/target.txt")
            td.size = len(data)
            td.mode = 0o644
            tf.addfile(td, io.BytesIO(data))

        hl_pkg = self.tmp / "hlpkg-1.0-1-x86_64-glibc.cruor.tar.zst"
        subprocess.run(["zstd", "-q", str(hl_tar), "-o", str(hl_pkg)], check=True)
        hl_root = self.tmp / "hlroot"
        CruorDB(hl_root).install_archive(hl_pkg, check_deps=False)
        self.assertEqual((hl_root / "usr" / "share" / "aaa-link.txt").read_bytes(), b"abc")
        self.assertEqual(
            os.stat(hl_root / "usr" / "share" / "aaa-link.txt").st_ino,
            os.stat(hl_root / "usr" / "share" / "target.txt").st_ino,
        )

    def test_cli_world_provides_owns_why_history_and_missing_repo(self) -> None:
        from cruor_pkg.cli import main as cli_main
        from cruor_pkg.db import read_world

        repo = self.tmp / "clirepo"
        root = self.tmp / "cliroot"
        (root / "etc").mkdir(parents=True)
        (root / "etc" / "cruor-world").write_text("", encoding="utf-8")

        s_real = self.tmp / "sreal"
        (s_real / "usr" / "bin").mkdir(parents=True)
        (s_real / "usr" / "bin" / "myreal").write_text("ok", encoding="utf-8")
        pack_package(s_real, PkgInfo(name="real-pkg", version="1.0", provides=["virt-alias"]), repo)
        build_index(repo)

        rc = cli_main(["pkg", "install", "virt-alias", "--root", str(root), "--repo", str(repo)])
        self.assertEqual(rc, 0)
        self.assertEqual(read_world(root), ["real-pkg"])
        self.assertEqual(cli_main(["pkg", "owns", "/usr/bin/myreal", "--root", str(root)]), 0)
        self.assertEqual(cli_main(["pkg", "why", "real-pkg", "--root", str(root)]), 0)
        self.assertEqual(cli_main(["pkg", "history", "--root", str(root)]), 0)
        self.assertEqual(cli_main(["pkg", "undo", "--root", str(root)]), 0)
        self.assertNotIn("real-pkg", CruorDB(root).list_installed())

        # _resolve_repo_source must handle RecipeError cleanly without traceback
        with patch("cruor_pkg.cli.find_project_root", side_effect=__import__("cruor_pkg.models", fromlist=["RecipeError"]).RecipeError("missing")):
            rc_err = cli_main(["pkg", "install", "something", "--root", str(root)])
            self.assertEqual(rc_err, 1)


if __name__ == "__main__":
    unittest.main()
