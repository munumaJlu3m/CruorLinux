#!/usr/bin/env bash
set -euo pipefail

CRUOR_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LIBC="glibc"
ARCH="x86_64"
REPO_SLUG="munumaJlu3m/CruorLinux"
ONLY=""

while [ $# -gt 0 ]; do
    case "$1" in
        --libc) LIBC="$2"; shift 2 ;;
        --arch) ARCH="$2"; shift 2 ;;
        --repo) REPO_SLUG="$2"; shift 2 ;;
        --only) ONLY="$2"; shift 2 ;;
        *) echo "Usage: $0 [--libc glibc|musl] [--arch x86_64] [--repo owner/name] [--only pkg1,pkg2]" >&2; exit 1 ;;
    esac
done

command -v gh >/dev/null 2>&1 || { echo "ERROR: gh CLI required" >&2; exit 1; }
REPO_DIR="$CRUOR_ROOT/out/repo/${LIBC}-${ARCH}"
[ -d "$REPO_DIR" ] || { echo "ERROR: repo dir missing: $REPO_DIR" >&2; exit 1; }

"$CRUOR_ROOT/cruor" --libc "$LIBC" --arch "$ARCH" pkg index "$REPO_DIR"

TAG="repo-${LIBC}-${ARCH}"
TITLE="CruorLinux Package Repository (${LIBC}/${ARCH})"

if ! gh release view "$TAG" --repo "$REPO_SLUG" >/dev/null 2>&1; then
    gh release create "$TAG" --repo "$REPO_SLUG" \
        --title "$TITLE" \
        --notes "Binary packages (.cruor.tar.zst) and INDEX.json for CruorLinux (${LIBC}/${ARCH}). Set CRUOR_REPO=https://github.com/${REPO_SLUG}/releases/download/${TAG}"
fi

FILES=("$REPO_DIR/INDEX.json")
if [ -n "$ONLY" ]; then
    IFS=',' read -r -a pkgs <<< "$ONLY"
    for p in "${pkgs[@]}"; do
        fname="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["packages"][sys.argv[2]]["filename"])' "$REPO_DIR/INDEX.json" "$p")"
        FILES+=("$REPO_DIR/$fname")
    done
else
    for f in "$REPO_DIR"/*.cruor.tar.zst; do
        [ -f "$f" ] && FILES+=("$f")
    done
fi

echo "[publish] Uploading ${#FILES[@]} assets to ${REPO_SLUG}@${TAG}..."
BATCH=()
for f in "${FILES[@]}"; do
    BATCH+=("$f")
    if [ ${#BATCH[@]} -ge 20 ]; then
        gh release upload "$TAG" "${BATCH[@]}" --repo "$REPO_SLUG" --clobber
        BATCH=()
    fi
done
if [ ${#BATCH[@]} -gt 0 ]; then
    gh release upload "$TAG" "${BATCH[@]}" --repo "$REPO_SLUG" --clobber
fi
echo "[publish] Done: https://github.com/${REPO_SLUG}/releases/download/${TAG}/INDEX.json"
