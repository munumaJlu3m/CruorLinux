#!/usr/bin/env bash
set -euo pipefail

CRUOR_ROOT="${CRUOR_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
source "$CRUOR_ROOT/profiles/common.env"

MANIFEST="${1:-$CRUOR_ROOT/scripts/sources-stage0.list}"
LOCKFILE="${MANIFEST%.list}.sha256"

mkdir -p "$CRUOR_SRC_DIR"

echo "[fetch] Cache dir: $CRUOR_SRC_DIR"
while IFS='|' read -r name ver fname url; do
    [[ -z "${name:-}" || "$name" == \#* ]] && continue
    dest="$CRUOR_SRC_DIR/$fname"
    if [ ! -f "$dest" ]; then
        echo "[fetch] Downloading $fname ($url)..."
        tmp="$dest.part.$$"
        curl -fL --connect-timeout 15 --speed-limit 2048 --speed-time 15 --retry 5 --retry-delay 2 -o "$tmp" "$url"
        mv -f "$tmp" "$dest"
    fi
    # Быстрая проверка целостности тарбола без распаковки
    case "$dest" in
        *.tar|*.tar.*|*.tgz|*.txz|*.tbz2)
            if ! tar -tf "$dest" >/dev/null 2>&1; then
                echo "ERROR: corrupted archive $dest" >&2
                rm -f "$dest"
                exit 1
            fi
            ;;
        *)
            if [ ! -s "$dest" ]; then
                echo "ERROR: empty file $dest" >&2
                rm -f "$dest"
                exit 1
            fi
            ;;
    esac
done < "$MANIFEST"

if [ -f "$LOCKFILE" ]; then
    echo "[fetch] Verifying SHA-256 against $LOCKFILE..."
    (cd "$CRUOR_SRC_DIR" && sha256sum -c "$LOCKFILE")
else
    echo "[fetch] Writing checksums to $LOCKFILE..."
    : > "$LOCKFILE"
    while IFS='|' read -r name ver fname url; do
        [[ -z "${name:-}" || "$name" == \#* ]] && continue
        (cd "$CRUOR_SRC_DIR" && sha256sum "$fname") >> "$LOCKFILE"
    done < "$MANIFEST"
fi

echo "[fetch] All Stage 0/1 archives verified."
