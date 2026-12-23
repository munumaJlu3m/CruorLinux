pkgname="cruor-compat"
pkgver="0.1.0"
pkgrel="1"
pkgdesc="Lightweight bubblewrap glibc compatibility runtime helper for CruorLinux musl edition"
pkgtype="repack"
arch="x86_64"
libc_support="musl glibc"
multilib="no"
depends="bubblewrap cruor-pkg"
depends_musl="musl bubblewrap cruor-pkg"

source=""
sha256=""

package() {
    install -d "$PKGDIR/usr/bin" "$PKGDIR/var/lib/cruor-compat"
    cat > "$PKGDIR/usr/bin/cruor-compat" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

COMPAT_ROOT="${CRUOR_COMPAT_ROOT:-/var/lib/cruor-compat}"
GLIBC_REPO="${CRUOR_GLIBC_REPO:-https://github.com/munumaJlu3m/CruorLinux/releases/download/repo-glibc-x86_64}"

usage() {
    cat >&2 <<'USAGE'
Usage:
  cruor-compat init [packages...]   Populate glibc compat sysroot via cruor-pkg
  cruor-compat run <cmd> [args...]  Execute a glibc binary inside bubblewrap compat layer
  cruor-compat shell                Launch interactive bash inside glibc compat layer
USAGE
    exit 2
}

cmd="${1:-}"
[ -n "$cmd" ] || usage
shift

case "$cmd" in
    init)
        mkdir -p "$COMPAT_ROOT"
        if [ $# -eq 0 ]; then
            set -- filesystem glibc gcc-libs zlib-ng bash coreutils
        fi
        exec cruor-pkg --libc glibc --arch x86_64 install --root "$COMPAT_ROOT" --repo "$GLIBC_REPO" "$@"
        ;;
    run|shell)
        if [ ! -e "$COMPAT_ROOT/usr/lib/ld-linux-x86-64.so.2" ] && [ ! -e "$COMPAT_ROOT/lib64/ld-linux-x86-64.so.2" ]; then
            echo "cruor-compat: compat root '$COMPAT_ROOT' not initialized. Run: cruor-compat init" >&2
            exit 1
        fi
        bwrap_args=(
            --bind "$COMPAT_ROOT/usr" /usr
            --symlink usr/bin /bin
            --symlink usr/bin /sbin
            --symlink usr/lib /lib
            --symlink usr/lib /lib64
            --ro-bind /etc /etc
            --bind /dev /dev
            --proc /proc
            --bind /sys /sys
            --bind /tmp /tmp
            --bind /run /run
            --bind "$HOME" "$HOME"
        )
        [ -d "$COMPAT_ROOT/usr/lib32" ] && bwrap_args+=(--symlink usr/lib32 /lib32)
        [ -f "$COMPAT_ROOT/etc/ld.so.cache" ] && bwrap_args+=(--ro-bind "$COMPAT_ROOT/etc/ld.so.cache" /etc/ld.so.cache)
        if [ "$cmd" = "shell" ]; then
            exec bwrap "${bwrap_args[@]}" /bin/bash -i
        fi
        [ $# -gt 0 ] || usage
        exec bwrap "${bwrap_args[@]}" "$@"
        ;;
    *)
        usage
        ;;
esac
EOF
    chmod 0755 "$PKGDIR/usr/bin/cruor-compat"
}
