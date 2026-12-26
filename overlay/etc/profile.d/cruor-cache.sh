if [ -n "${HOME:-}" ] && [ -n "${USER:-}" ] && [ "$(id -u)" -ne 0 ] && [ -d /tmp ]; then
    _cruor_cache="/tmp/.cache-${USER}"
    mkdir -p "$_cruor_cache" 2>/dev/null && chmod 0700 "$_cruor_cache" 2>/dev/null || true
    if [ -d "$_cruor_cache" ]; then
        export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$_cruor_cache}"
        if [ ! -e "${HOME}/.cache" ] && [ ! -L "${HOME}/.cache" ]; then
            ln -s "$_cruor_cache" "${HOME}/.cache" 2>/dev/null || true
        fi
    fi
    unset _cruor_cache
fi
