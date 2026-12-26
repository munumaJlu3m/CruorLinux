if [ -n "${HOME:-}" ] && [ -n "${USER:-}" ] && [ "$(id -u)" -ne 0 ] && [ -d /tmp ]; then
    _cruor_cache="/tmp/.cache-${USER}"
    mkdir -p "$_cruor_cache" 2>/dev/null && chmod 0700 "$_cruor_cache" 2>/dev/null || true
    if [ -d "$_cruor_cache" ]; then
        export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$_cruor_cache}"
        if [ ! -e "${HOME}/.cache" ] && [ ! -L "${HOME}/.cache" ]; then
            ln -s "$_cruor_cache" "${HOME}/.cache" 2>/dev/null || true
        fi
    fi

    _cruor_shaders="${HOME}/.local/share/cruor-shaders"
    if [ -d /games ] && [ -w /games ]; then
        _cruor_shaders="/games/.shader-cache/${USER}"
    fi
    mkdir -p "$_cruor_shaders/mesa" "$_cruor_shaders/nvidia" "$_cruor_shaders/dxvk" "$_cruor_shaders/vkd3d" 2>/dev/null || true
    export MESA_SHADER_CACHE_DIR="${MESA_SHADER_CACHE_DIR:-$_cruor_shaders/mesa}"
    export __GL_SHADER_DISK_CACHE_PATH="${__GL_SHADER_DISK_CACHE_PATH:-$_cruor_shaders/nvidia}"
    export DXVK_STATE_CACHE_PATH="${DXVK_STATE_CACHE_PATH:-$_cruor_shaders/dxvk}"
    export VKD3D_SHADER_CACHE_DIR="${VKD3D_SHADER_CACHE_DIR:-$_cruor_shaders/vkd3d}"
    unset _cruor_cache _cruor_shaders
fi
