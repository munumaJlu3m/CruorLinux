"""Topological dependency resolution for CruorLinux packages."""

from __future__ import annotations

from .models import DependencyError, PkgInfo


def _build_provider_map(packages: dict[str, PkgInfo]) -> dict[str, str]:
    providers: dict[str, str] = {}
    for pkg_name, info in packages.items():
        providers[pkg_name] = pkg_name
        for prov in info.provides:
            providers.setdefault(prov, pkg_name)
    return providers


def resolve_install_order(
    targets: list[str],
    available: dict[str, PkgInfo],
    installed: dict[str, PkgInfo],
) -> list[str]:
    """Resolve target package names and transitive deps in topological order."""
    avail_providers = _build_provider_map(available)
    inst_providers = _build_provider_map(installed)

    order: list[str] = []
    state: dict[str, int] = {}  # 0/missing=unvisited, 1=visiting, 2=done

    def visit(req: str, chain: list[str]) -> None:
        if req in avail_providers:
            pkg_name = avail_providers[req]
        elif req in inst_providers:
            # Already installed and not provided in repo -> satisfied
            return
        else:
            raise DependencyError(f"Unresolved dependency {req!r} (required by {' -> '.join(chain) or 'user'})")

        st = state.get(pkg_name, 0)
        if st == 2:
            return
        if st == 1:
            cycle = " -> ".join([*chain, pkg_name])
            raise DependencyError(f"Cyclic dependency detected: {cycle}")

        state[pkg_name] = 1
        info = available[pkg_name]
        for dep in info.depends:
            visit(dep, [*chain, pkg_name])
        state[pkg_name] = 2
        order.append(pkg_name)

    for target in targets:
        if target not in avail_providers:
            raise DependencyError(f"Package {target!r} not found in repository")
        visit(target, [])

    return order
