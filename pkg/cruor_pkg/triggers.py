"""Declarative post-transaction system triggers for cruor-pkg."""

from __future__ import annotations

import shutil
import subprocess
from pathlib import Path
from typing import Callable


def _trigger_ldconfig(root: Path) -> None:
    ldconfig = shutil.which("ldconfig")
    if not ldconfig:
        return
    etc_dir = root / "etc"
    if not (etc_dir / "ld.so.conf").exists():
        return
    # Best-effort: cross-root ldconfig may print permission warnings in rootless staging
    subprocess.run(
        [ldconfig, "-r", str(root)],
        check=False,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def _trigger_depmod(root: Path) -> None:
    depmod = shutil.which("depmod")
    if not depmod:
        return
    modules_dir = root / "usr" / "lib" / "modules"
    if not modules_dir.is_dir():
        return
    for kver_dir in sorted(modules_dir.iterdir()):
        if kver_dir.is_dir():
            subprocess.run(
                [depmod, "-b", str(root), kver_dir.name],
                check=False,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )


def _trigger_fontcache(root: Path) -> None:
    if root.resolve() != Path("/"):
        return
    fc_cache = shutil.which("fc-cache")
    if fc_cache:
        subprocess.run(
            [fc_cache, "-f"],
            check=False,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )


TRIGGER_HANDLERS: dict[str, Callable[[Path], None]] = {
    "ldconfig": _trigger_ldconfig,
    "depmod": _trigger_depmod,
    "fontcache": _trigger_fontcache,
}


def run_triggers(triggers: set[str], root: Path) -> list[str]:
    """Run all known triggers once for a transaction and return executed names."""
    executed: list[str] = []
    for name in sorted(triggers):
        handler = TRIGGER_HANDLERS.get(name)
        if handler is not None:
            handler(root)
            executed.append(name)
    return executed
