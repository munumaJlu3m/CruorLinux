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
from cruor_pkg.repo import build_index, install_packages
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


if __name__ == "__main__":
    unittest.main()
