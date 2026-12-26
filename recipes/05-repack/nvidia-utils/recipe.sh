pkgname="nvidia-utils"
pkgver="620.85.02"
pkgrel="2"
pkgdesc="NVIDIA userspace Vulkan/GL/EGL/NVDEC/NVENC libraries, firmware & tools (64+32-bit)"
pkgtype="repack"
arch="x86_64"
libc_support="glibc"
multilib="yes"
subpackages="nvidia-cuda nvidia-opencl nvidia-optix nvidia-dlss"
depends="glibc gcc-libs libglvnd vulkan-loader egl-wayland egl-gbm egl-x11 libx11 libxext wayland nvidia-open"
depends_32="glibc-32bit gcc-libs-32bit libglvnd-32bit vulkan-loader-32bit egl-wayland-32bit egl-gbm-32bit egl-x11-32bit libx11-32bit libxext-32bit wayland-32bit"
triggers="ldconfig"

subpkg_nvidia_cuda_desc="NVIDIA CUDA and NVVM runtime libraries"
subpkg_nvidia_cuda_depends="nvidia-utils"
subpkg_nvidia_cuda_triggers="ldconfig"

subpkg_nvidia_opencl_desc="NVIDIA OpenCL ICD and runtime libraries"
subpkg_nvidia_opencl_depends="nvidia-utils"
subpkg_nvidia_opencl_triggers="ldconfig"

subpkg_nvidia_optix_desc="NVIDIA OptiX ray-tracing runtime"
subpkg_nvidia_optix_depends="nvidia-utils"
subpkg_nvidia_optix_triggers="ldconfig"

subpkg_nvidia_dlss_desc="NVIDIA NGX / DLSS runtime libraries and Proton DLLs"
subpkg_nvidia_dlss_depends="nvidia-utils"
subpkg_nvidia_dlss_triggers="ldconfig"

source="NVIDIA-Linux-x86_64-${pkgver}.run::https://us.download.nvidia.com/XFree86/Linux-x86_64/${pkgver}/NVIDIA-Linux-x86_64-${pkgver}.run"
sha256="7e4d8a1e690ca3d4b9bd5650d19450b864ef970eb4d0a8b3a74dfcb84395e534"

prepare() {
    rm -rf nv
    mkdir -p nv
    local runf="$CRUOR_SRC_DIR/NVIDIA-Linux-x86_64-${pkgver}.run"
    local skip
    skip="$(sed -n 's/^skip=//p' "$runf" | head -n1)"
    tail -n +"$skip" "$runf" | zstd -d | tar --no-same-owner -xf - -C nv
}

_install_nv_libs() {
    local src_dir="$1"
    local dst_lib="$2"

    install -d "$dst_lib" "$dst_lib/vdpau" "$dst_lib/gbm"

    for f in "$src_dir"/*.so*; do
        [ -e "$f" ] || continue
        local base
        base="$(basename "$f")"
        case "$base" in
            libGL.so*|libGLX.so*|libEGL.so*|libGLESv1_CM.so*|libGLESv2.so*|libOpenGL.so*|libGLdispatch.so*) continue ;;
            libnvidia-egl-wayland.so*|libnvidia-egl-gbm.so*|libnvidia-egl-xlib.so*|libnvidia-egl-xcb.so*) continue ;;
            libnvidia-gtk2.so*|libnvidia-gtk3.so*|libGLX_installcheck.so*) continue ;;
            libvdpau_nvidia.so.*)
                install -m755 "$f" "$dst_lib/vdpau/$base"
                ln -sfn "$base" "$dst_lib/vdpau/libvdpau_nvidia.so.1"
                ln -sfn libvdpau_nvidia.so.1 "$dst_lib/vdpau/libvdpau_nvidia.so"
                continue
                ;;
        esac
        install -m755 "$f" "$dst_lib/$base"
    done

    # Core soname/version symlinks expected by GLVND, Vulkan, CUDA, GBM, VideoSDK
    ln -sfn "libGLX_nvidia.so.${pkgver}" "$dst_lib/libGLX_nvidia.so.0"
    ln -sfn "libGLX_nvidia.so.${pkgver}" "$dst_lib/libGLX_indirect.so.0"
    ln -sfn "libEGL_nvidia.so.${pkgver}" "$dst_lib/libEGL_nvidia.so.0"
    ln -sfn "libGLESv1_CM_nvidia.so.${pkgver}" "$dst_lib/libGLESv1_CM_nvidia.so.1"
    ln -sfn "libGLESv2_nvidia.so.${pkgver}" "$dst_lib/libGLESv2_nvidia.so.2"
    ln -sfn "libnvidia-allocator.so.${pkgver}" "$dst_lib/libnvidia-allocator.so.1"
    ln -sfn "libnvidia-allocator.so.1" "$dst_lib/libnvidia-allocator.so"
    ln -sfn "../libnvidia-allocator.so.1" "$dst_lib/gbm/nvidia-drm_gbm.so"
    ln -sfn "libnvidia-fbc.so.${pkgver}" "$dst_lib/libnvidia-fbc.so.1"
    ln -sfn "libnvidia-fbc.so.1" "$dst_lib/libnvidia-fbc.so"
    ln -sfn "libnvcuvid.so.${pkgver}" "$dst_lib/libnvcuvid.so.1"
    ln -sfn "libnvcuvid.so.1" "$dst_lib/libnvcuvid.so"
    ln -sfn "libnvidia-encode.so.${pkgver}" "$dst_lib/libnvidia-encode.so.1"
    ln -sfn "libnvidia-encode.so.1" "$dst_lib/libnvidia-encode.so"
    ln -sfn "libnvidia-opticalflow.so.${pkgver}" "$dst_lib/libnvidia-opticalflow.so.1"
    ln -sfn "libnvidia-opticalflow.so.1" "$dst_lib/libnvidia-opticalflow.so"
    if [ -e "$dst_lib/libnvidia-ml.so.${pkgver}" ]; then
        ln -sfn "libnvidia-ml.so.${pkgver}" "$dst_lib/libnvidia-ml.so.1"
        ln -sfn "libnvidia-ml.so.1" "$dst_lib/libnvidia-ml.so"
    fi
    if [ -e "$dst_lib/libcuda.so.${pkgver}" ]; then
        ln -sfn "libcuda.so.${pkgver}" "$dst_lib/libcuda.so.1"
        ln -sfn "libcuda.so.1" "$dst_lib/libcuda.so"
    fi
    if [ -e "$dst_lib/libnvidia-opencl.so.${pkgver}" ]; then
        ln -sfn "libnvidia-opencl.so.${pkgver}" "$dst_lib/libnvidia-opencl.so.1"
    fi
    if [ -e "$dst_lib/libOpenCL.so.1.0.0" ]; then
        ln -sfn "libOpenCL.so.1.0.0" "$dst_lib/libOpenCL.so.1.0"
        ln -sfn "libOpenCL.so.1.0" "$dst_lib/libOpenCL.so.1"
        ln -sfn "libOpenCL.so.1" "$dst_lib/libOpenCL.so"
    fi
    if [ -e "$dst_lib/libnvidia-ptxjitcompiler.so.${pkgver}" ]; then
        ln -sfn "libnvidia-ptxjitcompiler.so.${pkgver}" "$dst_lib/libnvidia-ptxjitcompiler.so.1"
        ln -sfn "libnvidia-ptxjitcompiler.so.1" "$dst_lib/libnvidia-ptxjitcompiler.so"
    fi
    if [ -e "$dst_lib/libnvidia-nvvm.so.${pkgver}" ]; then
        ln -sfn "libnvidia-nvvm.so.${pkgver}" "$dst_lib/libnvidia-nvvm.so.4"
        ln -sfn "libnvidia-nvvm.so.4" "$dst_lib/libnvidia-nvvm.so"
    fi
    if [ -e "$dst_lib/libnvidia-cfg.so.${pkgver}" ]; then
        ln -sfn "libnvidia-cfg.so.${pkgver}" "$dst_lib/libnvidia-cfg.so.1"
        ln -sfn "libnvidia-cfg.so.1" "$dst_lib/libnvidia-cfg.so"
    fi
    if [ -e "$dst_lib/libnvidia-vksc-core.so.${pkgver}" ]; then
        ln -sfn "libnvidia-vksc-core.so.${pkgver}" "$dst_lib/libnvidia-vksc-core.so.1"
    fi
    if [ -e "$dst_lib/libnvoptix.so.${pkgver}" ]; then
        ln -sfn "libnvoptix.so.${pkgver}" "$dst_lib/libnvoptix.so.1"
    fi
    if [ -e "$dst_lib/libcudadebugger.so.${pkgver}" ]; then
        ln -sfn "libcudadebugger.so.${pkgver}" "$dst_lib/libcudadebugger.so.1"
    fi
    if [ -e "$dst_lib/libnvidia-sandboxutils.so.${pkgver}" ]; then
        ln -sfn "libnvidia-sandboxutils.so.${pkgver}" "$dst_lib/libnvidia-sandboxutils.so.1"
        ln -sfn "libnvidia-sandboxutils.so.1" "$dst_lib/libnvidia-sandboxutils.so"
    fi
}

package() {
    local nv="$PWD/nv"
    _install_nv_libs "$nv" "$PKGDIR/usr/lib"

    # Move Xorg/Xwayland module extension if extracted into lib root
    if [ -e "$PKGDIR/usr/lib/libglxserver_nvidia.so.${pkgver}" ]; then
        install -d "$PKGDIR/usr/lib/nvidia/xorg"
        mv "$PKGDIR/usr/lib/libglxserver_nvidia.so.${pkgver}" "$PKGDIR/usr/lib/nvidia/xorg/"
        ln -sfn "libglxserver_nvidia.so.${pkgver}" "$PKGDIR/usr/lib/nvidia/xorg/libglxserver_nvidia.so.1"
        ln -sfn "libglxserver_nvidia.so.1" "$PKGDIR/usr/lib/nvidia/xorg/libglxserver_nvidia.so"
    fi

    # Utilities
    install -d "$PKGDIR/usr/bin"
    for bin in nvidia-smi nvidia-persistenced nvidia-powerd nvidia-debugdump \
               nvidia-cuda-mps-control nvidia-cuda-mps-server nvidia-ngx-updater \
               nvidia-pcc nvidia-xconfig; do
        [ -f "$nv/$bin" ] && install -m755 "$nv/$bin" "$PKGDIR/usr/bin/"
    done
    [ -f "$nv/nvidia-modprobe" ] && install -m4755 "$nv/nvidia-modprobe" "$PKGDIR/usr/bin/nvidia-modprobe"

    # GSP firmware compressed with zstd (kernel CONFIG_FW_LOADER_COMPRESS_ZSTD=y)
    install -d "$PKGDIR/usr/lib/firmware/nvidia/${pkgver}"
    cp -a "$nv/firmware/"*.bin "$PKGDIR/usr/lib/firmware/nvidia/${pkgver}/"
    chmod 0644 "$PKGDIR/usr/lib/firmware/nvidia/${pkgver}/"*.bin
    zstd -q -T0 -19 --rm "$PKGDIR/usr/lib/firmware/nvidia/${pkgver}/"*.bin

    # Proton / Wine base NGX DLLs (DLSS extras split into nvidia-dlss)
    install -d "$PKGDIR/usr/lib/nvidia/wine"
    for dll in _nvngx.dll nvngx.dll nvngx_update.exe; do
        [ -f "$nv/$dll" ] && install -m755 "$nv/$dll" "$PKGDIR/usr/lib/nvidia/wine/"
    done

    # Vulkan / EGL ICD manifests
    install -Dm644 "$nv/nvidia_icd.json" "$PKGDIR/usr/share/vulkan/icd.d/nvidia_icd.json"
    install -Dm644 "$nv/nvidia_layers.json" "$PKGDIR/usr/share/vulkan/implicit_layer.d/nvidia_layers.json"
    install -Dm644 "$nv/10_nvidia.json" "$PKGDIR/usr/share/glvnd/egl_vendor.d/10_nvidia.json"
    [ -f "$nv/09_nvidia_wayland2.json" ] && install -Dm644 "$nv/09_nvidia_wayland2.json" "$PKGDIR/usr/share/egl/egl_external_platform.d/09_nvidia_wayland2.json"
    [ -f "$nv/nvidia_icd_vksc.json" ] && install -Dm644 "$nv/nvidia_icd_vksc.json" "$PKGDIR/usr/share/vulkansc/icd.d/nvidia_icd_vksc.json"
    [ -f "$nv/sandboxutils-filelist.json" ] && install -Dm644 "$nv/sandboxutils-filelist.json" "$PKGDIR/usr/share/nvidia/sandboxutils-filelist.json"

    # Stage split subpackage payloads into WORKDIR for subpackage callbacks
    rm -rf "$WORKDIR/split"
    install -d "$WORKDIR/split/cuda/usr/lib" "$WORKDIR/split/opencl/usr/lib" \
               "$WORKDIR/split/opencl/etc/OpenCL/vendors" "$WORKDIR/split/optix/usr/lib" \
               "$WORKDIR/split/optix/usr/share/nvidia" "$WORKDIR/split/dlss/usr/lib/nvidia/wine"
    shopt -s nullglob
    for f in "$PKGDIR/usr/lib"/libcuda* "$PKGDIR/usr/lib"/libnvidia-ptxjitcompiler* "$PKGDIR/usr/lib"/libnvidia-nvvm*; do
        [ -e "$f" ] || [ -L "$f" ] || continue
        mv "$f" "$WORKDIR/split/cuda/usr/lib/"
    done
    for f in "$PKGDIR/usr/lib"/libnvidia-opencl* "$PKGDIR/usr/lib"/libOpenCL*; do
        [ -e "$f" ] || [ -L "$f" ] || continue
        mv "$f" "$WORKDIR/split/opencl/usr/lib/"
    done
    [ -f "$nv/nvidia.icd" ] && install -m644 "$nv/nvidia.icd" "$WORKDIR/split/opencl/etc/OpenCL/vendors/nvidia.icd"
    for f in "$PKGDIR/usr/lib"/libnvoptix*; do
        [ -e "$f" ] || [ -L "$f" ] || continue
        mv "$f" "$WORKDIR/split/optix/usr/lib/"
    done
    [ -f "$nv/nvoptix.bin" ] && install -m644 "$nv/nvoptix.bin" "$WORKDIR/split/optix/usr/share/nvidia/nvoptix.bin"
    for f in "$PKGDIR/usr/lib"/libnvidia-ngx-builtin*; do
        [ -e "$f" ] || [ -L "$f" ] || continue
        mv "$f" "$WORKDIR/split/dlss/usr/lib/"
    done
    for dll in "$nv/nvngx_dlssg.dll" "$nv/ngx-builtins/nvngx_dlssd.dll"; do
        [ -f "$dll" ] && install -m755 "$dll" "$WORKDIR/split/dlss/usr/lib/nvidia/wine/"
    done
    shopt -u nullglob
}

package_nvidia_cuda() {
    cp -a "$WORKDIR/split/cuda/." "$PKGDIR/"
}

package_nvidia_opencl() {
    cp -a "$WORKDIR/split/opencl/." "$PKGDIR/"
}

package_nvidia_optix() {
    cp -a "$WORKDIR/split/optix/." "$PKGDIR/"
}

package_nvidia_dlss() {
    cp -a "$WORKDIR/split/dlss/." "$PKGDIR/"
}

package_32() {
    local nv="$PWD/nv"
    _install_nv_libs "$nv/32" "$PKGDIR/usr/lib32"
}
