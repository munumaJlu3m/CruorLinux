"""Data models and serialization for CruorLinux packages."""

from __future__ import annotations

from dataclasses import dataclass, field
from pathlib import PurePosixPath


class CruorPkgError(Exception):
    """Base error for cruor-pkg operations."""


class PackageConflictError(CruorPkgError):
    """Raised when installing a package conflicts with existing packages or files."""


class DependencyError(CruorPkgError):
    """Raised when package dependencies cannot be satisfied."""


class VerificationError(CruorPkgError):
    """Raised when package checksum or manifest verification fails."""


class RecipeError(CruorPkgError):
    """Raised when parsing or building a recipe fails."""


def validate_relpath(relpath: str) -> str:
    """Validate and normalize a relative archive/rootfs path without leading slash."""
    cleaned = relpath.removeprefix("./").lstrip("/")
    if not cleaned or cleaned == ".":
        raise VerificationError(f"Invalid empty relative path: {relpath!r}")
    pure = PurePosixPath(cleaned)
    if ".." in pure.parts:
        raise VerificationError(f"Path traversal not allowed: {relpath!r}")
    if pure.parts[0] == ".cruor":
        raise VerificationError(f"Reserved .cruor metadata path in payload: {relpath!r}")
    return pure.as_posix()


_USRMERGE_PREFIXES = (
    ("bin/", "usr/bin/"),
    ("sbin/", "usr/sbin/"),
    ("lib/", "usr/lib/"),
    ("lib32/", "usr/lib32/"),
    ("lib64/", "usr/lib/"),
    ("usr/lib64/", "usr/lib/"),
)


def normalize_usrmerge_path(relpath: str, sbin_merged: bool = False) -> str:
    """Map top-level usrmerge alias paths to their canonical usr/ equivalents."""
    clean = relpath.removeprefix("./").lstrip("/")
    for src, dst in _USRMERGE_PREFIXES:
        if clean.startswith(src):
            mapped = dst + clean[len(src):]
            if sbin_merged and mapped.startswith("usr/sbin/"):
                return "usr/bin/" + mapped[len("usr/sbin/"):]
            return mapped
    if sbin_merged and clean.startswith("usr/sbin/"):
        return "usr/bin/" + clean[len("usr/sbin/"):]
    return clean


def _parse_list(raw: str) -> list[str]:
    return [tok for tok in raw.split() if tok]


@dataclass(slots=True)
class PkgInfo:
    """Metadata stored in .cruor/PKGINFO and the local package database."""

    name: str
    version: str
    release: str = "1"
    arch: str = "x86_64"
    libc: str = "glibc"
    pkgtype: str = "source"
    description: str = ""
    depends: list[str] = field(default_factory=list)
    provides: list[str] = field(default_factory=list)
    conflicts: list[str] = field(default_factory=list)
    triggers: list[str] = field(default_factory=list)
    conffiles: list[str] = field(default_factory=list)
    size: int = 0
    build_date: str = ""

    def __post_init__(self) -> None:
        if not self.name or "/" in self.name or " " in self.name:
            raise VerificationError(f"Invalid package name: {self.name!r}")
        if not self.version or "/" in self.version or " " in self.version:
            raise VerificationError(f"Invalid package version: {self.version!r}")
        if self.pkgtype not in {"source", "repack", "meta"}:
            raise VerificationError(f"Invalid pkgtype: {self.pkgtype!r}")
        self.conffiles = [validate_relpath(p) for p in self.conffiles]

    @property
    def full_version(self) -> str:
        return f"{self.version}-{self.release}"

    @property
    def filename(self) -> str:
        return f"{self.name}-{self.version}-{self.release}-{self.arch}-{self.libc}.cruor.tar.zst"

    def to_pkginfo_text(self) -> str:
        lines = [
            f"name = {self.name}",
            f"version = {self.version}",
            f"release = {self.release}",
            f"arch = {self.arch}",
            f"libc = {self.libc}",
            f"pkgtype = {self.pkgtype}",
            f"description = {self.description}",
            f"depends = {' '.join(self.depends)}",
            f"provides = {' '.join(self.provides)}",
            f"conflicts = {' '.join(self.conflicts)}",
            f"triggers = {' '.join(self.triggers)}",
            f"conffiles = {' '.join(self.conffiles)}",
            f"size = {self.size}",
            f"build_date = {self.build_date}",
        ]
        return "\n".join(lines) + "\n"

    @classmethod
    def from_pkginfo_text(cls, text: str) -> "PkgInfo":
        kv: dict[str, str] = {}
        for line in text.splitlines():
            stripped = line.strip()
            if not stripped or stripped.startswith("#"):
                continue
            if "=" not in stripped:
                raise VerificationError(f"Malformed PKGINFO line: {line!r}")
            key, val = stripped.split("=", 1)
            kv[key.strip()] = val.strip()

        required = ("name", "version")
        for req in required:
            if req not in kv or not kv[req]:
                raise VerificationError(f"Missing required PKGINFO field: {req}")

        return cls(
            name=kv["name"],
            version=kv["version"],
            release=kv.get("release", "1"),
            arch=kv.get("arch", "x86_64"),
            libc=kv.get("libc", "glibc"),
            pkgtype=kv.get("pkgtype", "source"),
            description=kv.get("description", ""),
            depends=_parse_list(kv.get("depends", "")),
            provides=_parse_list(kv.get("provides", "")),
            conflicts=_parse_list(kv.get("conflicts", "")),
            triggers=_parse_list(kv.get("triggers", "")),
            conffiles=_parse_list(kv.get("conffiles", "") or kv.get("backup", "")),
            size=int(kv.get("size", "0")),
            build_date=kv.get("build_date", ""),
        )

    def to_dict(self) -> dict:
        return {
            "name": self.name,
            "version": self.version,
            "release": self.release,
            "arch": self.arch,
            "libc": self.libc,
            "pkgtype": self.pkgtype,
            "description": self.description,
            "depends": list(self.depends),
            "provides": list(self.provides),
            "conflicts": list(self.conflicts),
            "triggers": list(self.triggers),
            "conffiles": list(self.conffiles),
            "size": self.size,
            "build_date": self.build_date,
        }

    @classmethod
    def from_dict(cls, data: dict) -> "PkgInfo":
        return cls(
            name=data["name"],
            version=data["version"],
            release=str(data.get("release", "1")),
            arch=data.get("arch", "x86_64"),
            libc=data.get("libc", "glibc"),
            pkgtype=data.get("pkgtype", "source"),
            description=data.get("description", ""),
            depends=list(data.get("depends", [])),
            provides=list(data.get("provides", [])),
            conflicts=list(data.get("conflicts", [])),
            triggers=list(data.get("triggers", [])),
            conffiles=list(data.get("conffiles", data.get("backup", []))),
            size=int(data.get("size", 0)),
            build_date=data.get("build_date", ""),
        )


@dataclass(slots=True)
class FileEntry:
    """Single filesystem entry tracked in .cruor/FILES."""

    relpath: str
    ftype: str  # 'f' regular file, 'd' directory, 'l' symlink
    mode: str
    sha256: str
    size: int
    link_target: str = ""

    def to_line(self) -> str:
        safe_target = self.link_target.replace("\\", "\\\\").replace("\t", "\\t").replace("\n", "\\n")
        safe_path = self.relpath.replace("\\", "\\\\").replace("\t", "\\t").replace("\n", "\\n")
        return f"{self.ftype}\t{self.mode}\t{self.sha256}\t{self.size}\t{safe_target}\t{safe_path}"

    @classmethod
    def from_line(cls, line: str) -> "FileEntry":
        parts = line.rstrip("\n").split("\t")
        if len(parts) != 6:
            raise VerificationError(f"Malformed FILES line: {line!r}")
        ftype, mode, sha256, size_s, target_raw, path_raw = parts

        def _unescape(val: str) -> str:
            out: list[str] = []
            i = 0
            while i < len(val):
                if val[i] == "\\" and i + 1 < len(val):
                    nxt = val[i + 1]
                    if nxt == "t":
                        out.append("\t")
                    elif nxt == "n":
                        out.append("\n")
                    elif nxt == "\\":
                        out.append("\\")
                    else:
                        out.append(val[i : i + 2])
                    i += 2
                else:
                    out.append(val[i])
                    i += 1
            return "".join(out)

        relpath = validate_relpath(_unescape(path_raw))
        return cls(
            relpath=relpath,
            ftype=ftype,
            mode=mode,
            sha256=sha256,
            size=int(size_s),
            link_target=_unescape(target_raw),
        )


@dataclass(slots=True)
class PackageArchive:
    """In-memory inspection result for a .cruor.tar.zst package."""

    path: str
    pkginfo: PkgInfo
    files: list[FileEntry]
    install_script: str | None = None
