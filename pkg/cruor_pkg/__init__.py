"""CruorLinux custom minimal package manager and recipe builder."""

__version__ = "0.3.0"

from .models import (
    CruorPkgError,
    DependencyError,
    FileEntry,
    PackageArchive,
    PackageConflictError,
    PkgInfo,
    RecipeError,
    VerificationError,
)

__all__ = [
    "__version__",
    "CruorPkgError",
    "DependencyError",
    "FileEntry",
    "PackageArchive",
    "PackageConflictError",
    "PkgInfo",
    "RecipeError",
    "VerificationError",
]
