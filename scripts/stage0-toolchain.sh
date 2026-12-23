#!/usr/bin/env bash
set -euo pipefail

CRUOR_ROOT="${CRUOR_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
source "$CRUOR_ROOT/profiles/common.env"
source "$CRUOR_ROOT/profiles/${CRUOR_LIBC:-glibc}-${CRUOR_ARCH:-x86_64}.env"

if [ "$CRUOR_LIBC" != "glibc" ] && [ "$CRUOR_LIBC" != "musl" ]; then
    echo "ERROR: unsupported CRUOR_LIBC='$CRUOR_LIBC' (expected glibc or musl)" >&2
    exit 1
fi

LFS="$CRUOR_STAGE1_DIR"
TOOLS="$CRUOR_STAGE0_DIR"
STAMPS="$CRUOR_BUILD_DIR/stamps-${CRUOR_LIBC}"
WORK="$CRUOR_BUILD_DIR/stage0-work-${CRUOR_LIBC}"

mkdir -p "$CRUOR_WORK_TMP" "$LFS" "$TOOLS" "$STAMPS" "$WORK"

STOP_AFTER=""
while [ $# -gt 0 ]; do
    case "$1" in
        --clean)
            rm -rf "$LFS" "$TOOLS" "$STAMPS" "$WORK"
            mkdir -p "$LFS" "$TOOLS" "$STAMPS" "$WORK"
            shift
            ;;
        --until)
            STOP_AFTER="$2"
            shift 2
            ;;
        *)
            echo "Unknown option: $1" >&2
            exit 2
            ;;
    esac
done

export LFS TOOLS
export PATH="$TOOLS/bin:$PATH"
unset CONFIG_SITE CFLAGS CXXFLAGS LDFLAGS
export LC_ALL="POSIX"

step_done() { [ -f "$STAMPS/$1.done" ]; }
mark_done() {
    touch "$STAMPS/$1.done"
    echo "[stage0] === COMPLETED: $1 ==="
    if [ "$STOP_AFTER" = "$1" ]; then
        echo "[stage0] Stopping after $1 as requested."
        exit 0
    fi
}

extract_clean() {
    local archive="$1"
    local dest="$2"
    rm -rf "$dest"
    mkdir -p "$dest"
    tar -xf "$CRUOR_SRC_DIR/$archive" -C "$dest"
    # Возвращаем путь к единственной вложенной директории исходников
    local top
    top="$(find "$dest" -mindepth 1 -maxdepth 1 -type d | head -n1)"
    printf '%s\n' "$top"
}

init_rootfs_layout() {
    mkdir -p "$LFS"/{etc,var,usr/{bin,lib,include,share},boot,dev,home,mnt,proc,root,run,sys,tmp,tools,cruor}
    mkdir -p "$LFS/var"/{db/cruor/installed,lib,log,service,tmp}
    chmod 1777 "$LFS/tmp" "$LFS/var/tmp"

    ln -sfn usr/bin "$LFS/bin"
    ln -sfn usr/bin "$LFS/sbin"
    ln -sfn bin "$LFS/usr/sbin"
    ln -sfn usr/lib "$LFS/lib"
    ln -sfn usr/lib "$LFS/lib64"
    ln -sfn lib "$LFS/usr/lib64"
    if [ "$CRUOR_MULTILIB" = "yes" ]; then
        mkdir -p "$LFS/usr/lib32"
        ln -sfn usr/lib32 "$LFS/lib32"
    fi

    cat > "$LFS/etc/passwd" <<'EOF'
root:x:0:0:root:/root:/bin/bash
nobody:x:65534:65534:Unprivileged User:/dev/null:/bin/false
EOF
    cat > "$LFS/etc/group" <<'EOF'
root:x:0:
bin:x:1:
sys:x:2:
kmem:x:3:
tty:x:5:
tape:x:4:
daemon:x:6:
disk:x:8:
lp:x:9:
dialout:x:10:
audio:x:11:
video:x:12:
utmp:x:13:
cdrom:x:15:
input:x:24:
render:x:26:
seat:x:27:
nogroup:x:65534:
EOF
    cat > "$LFS/etc/ld.so.conf" <<'EOF'
/usr/lib
/usr/lib32
EOF
    if [ "$CRUOR_LIBC" = "musl" ]; then
        cat > "$LFS/etc/ld-musl-x86_64.path" <<'EOF'
/usr/lib
/usr/local/lib
EOF
    fi
}

build_binutils_pass1() {
    local src
    src="$(extract_clean binutils-2.47.tar.xz "$WORK/binutils-p1")"
    mkdir -p "$src/build"
    (
        cd "$src/build"
        LDFLAGS="$LDFLAGS_LOWMEM" ../configure \
            --prefix="$TOOLS" \
            --with-sysroot="$LFS" \
            --target="$CRUOR_TRIPLET" \
            --disable-nls \
            --enable-gprofng=no \
            --disable-werror \
            --enable-new-dtags \
            --enable-default-hash-style=gnu
        make -j"$BUILD_JOBS"
        make install
    )
    rm -rf "$WORK/binutils-p1"
}

build_gcc_pass1() {
    local src
    src="$(extract_clean gcc-16.2.0.tar.xz "$WORK/gcc-p1")"
    tar -xf "$CRUOR_SRC_DIR/mpfr-4.2.2.tar.xz" -C "$src" && mv "$src/mpfr-4.2.2" "$src/mpfr"
    tar -xf "$CRUOR_SRC_DIR/gmp-6.3.0.tar.xz" -C "$src" && mv "$src/gmp-6.3.0" "$src/gmp"
    tar -xf "$CRUOR_SRC_DIR/mpc-1.4.1.tar.xz" -C "$src" && mv "$src/mpc-1.4.1" "$src/mpc"

    sed -e '/m64=/s/lib64/lib/' -i.orig "$src/gcc/config/i386/t-linux64"

    mkdir -p "$src/build"
    (
        cd "$src/build"
        local libc_opt=()
        if [ "$CRUOR_LIBC" = "glibc" ]; then
            libc_opt+=(--with-glibc-version=2.44)
        fi
        LDFLAGS="$LDFLAGS_LOWMEM" ../configure \
            --target="$CRUOR_TRIPLET" \
            --prefix="$TOOLS" \
            "${libc_opt[@]}" \
            --with-sysroot="$LFS" \
            --with-newlib \
            --without-headers \
            --enable-default-pie \
            --enable-default-ssp \
            --disable-nls \
            --disable-shared \
            --disable-multilib \
            --disable-threads \
            --disable-libatomic \
            --disable-libgomp \
            --disable-libquadmath \
            --disable-libssp \
            --disable-libvtv \
            --disable-libstdcxx \
            --enable-languages=c,c++
        make -j"$BUILD_JOBS" all-gcc
        make -j"$BUILD_JOBS" all-target-libgcc
        make install-gcc
        make install-target-libgcc
    )

    local libgcc_dir
    libgcc_dir="$(dirname "$("$TOOLS/bin/${CRUOR_TRIPLET}-gcc" -print-libgcc-file-name)")"
    cat "$src/gcc/limitx.h" "$src/gcc/glimits.h" "$src/gcc/limity.h" > "$libgcc_dir/include/limits.h"
    rm -rf "$WORK/gcc-p1"
}

build_linux_headers() {
    local src
    src="$(extract_clean linux-6.18.70.tar.xz "$WORK/linux-hdr")"
    (
        cd "$src"
        make mrproper
        make headers
        find usr/include -type f ! -name '*.h' -delete
        cp -rv usr/include "$LFS/usr/"
    )
    rm -rf "$WORK/linux-hdr"
}

build_libc_pass1() {
    local test_c="$WORK/sanity.c"
    local test_bin="$WORK/sanity.out"
    local expected_interp="ld-linux-x86-64.so.2"

    if [ "$CRUOR_LIBC" = "musl" ]; then
        expected_interp="ld-musl-x86_64.so.1"
        local src
        src="$(extract_clean musl-1.2.6.tar.gz "$WORK/musl-p1")"
        (
            cd "$src"
            CROSS_COMPILE="${CRUOR_TRIPLET}-" \
            ./configure \
                --prefix=/usr \
                --syslibdir=/usr/lib \
                --target="$CRUOR_TRIPLET" \
                --disable-gcc-wrapper
            make -j"$BUILD_JOBS"
            make DESTDIR="$LFS" install
        )
        ln -sfn libc.so "$LFS/usr/lib/ld-musl-x86_64.so.1"
        ln -sfn ../lib/ld-musl-x86_64.so.1 "$LFS/usr/bin/ldd"
        printf '#!/bin/sh\nexit 0\n' > "$LFS/usr/bin/ldconfig"
        chmod 0755 "$LFS/usr/bin/ldconfig"
        cat > "$WORK/__stack_chk_fail_local.c" <<'EOF'
extern void __stack_chk_fail(void);
void __stack_chk_fail_local(void) { __stack_chk_fail(); }
EOF
        "${CRUOR_TRIPLET}-gcc" -O2 -fPIC -c "$WORK/__stack_chk_fail_local.c" -o "$WORK/__stack_chk_fail_local.o"
        "${CRUOR_TRIPLET}-ar" rcs "$LFS/usr/lib/libssp_nonshared.a" "$WORK/__stack_chk_fail_local.o"
        rm -rf "$WORK/musl-p1" "$WORK/__stack_chk_fail_local.c" "$WORK/__stack_chk_fail_local.o"
    else
        local src
        src="$(extract_clean glibc-2.44.tar.xz "$WORK/glibc-p1")"
        mkdir -p "$src/build"
        (
            cd "$src/build"
            echo "rootsbindir=/usr/bin" > configparms
            ../configure \
                --prefix=/usr \
                --host="$CRUOR_TRIPLET" \
                --build="$("$src/scripts/config.guess")" \
                --enable-kernel=5.4 \
                --with-headers="$LFS/usr/include" \
                --disable-nscd \
                libc_cv_slibdir=/usr/lib
            make -j"$BUILD_JOBS"
            make DESTDIR="$LFS" install
        )
        # Гарантируем, что ld.so виден и по /lib64/ld-linux-x86-64.so.2, и в /usr/lib
        sed '/RTLDLIST=/s@/usr@@g' -i "$LFS/usr/bin/ldd" || true
        rm -rf "$WORK/glibc-p1"
    fi

    # Проверка работоспособности кросс-компилятора и динамического загрузчика
    echo 'int main(void) { return 0; }' > "$test_c"
    "$TOOLS/bin/${CRUOR_TRIPLET}-gcc" "$test_c" -o "$test_bin"
    readelf -l "$test_bin" | grep -F "$expected_interp"
    rm -f "$test_c" "$test_bin"
}

build_libstdcxx_pass1() {
    local src
    src="$(extract_clean gcc-16.2.0.tar.xz "$WORK/libstdcxx-p1")"
    mkdir -p "$src/build"
    (
        cd "$src/build"
        local cxx_extra=()
        [ "$CRUOR_LIBC" = "musl" ] && cxx_extra+=(--disable-symvers)
        ../libstdc++-v3/configure \
            --host="$CRUOR_TRIPLET" \
            --build="$("$src/config.guess")" \
            --prefix=/usr \
            --disable-multilib \
            --disable-nls \
            --disable-libstdcxx-pch \
            "${cxx_extra[@]}" \
            --with-gxx-include-dir="/usr/include/c++/16.2.0"
        make -j"$BUILD_JOBS"
        make DESTDIR="$LFS" install
    )
    mkdir -p "$TOOLS/$CRUOR_TRIPLET/include/c++"
    ln -sfn "$LFS/usr/include/c++/16.2.0" "$TOOLS/$CRUOR_TRIPLET/include/c++/16.2.0"
    find "$LFS/usr/lib" -name 'libstdc++*.la' -o -name 'libsupc++*.la' | xargs -r rm -f

    # Проверка C++ кросс-компиляции с sysroot
    local test_cpp="$WORK/sanity.cpp"
    local test_bin="$WORK/sanity_cpp.out"
    local expected_interp="ld-linux-x86-64.so.2"
    [ "$CRUOR_LIBC" = "musl" ] && expected_interp="ld-musl-x86_64.so.1"
    printf '#include <vector>\nint main() { std::vector<int> v{1}; return (int)v.size() - 1; }\n' > "$test_cpp"
    "$TOOLS/bin/${CRUOR_TRIPLET}-g++" "$test_cpp" -o "$test_bin"
    readelf -l "$test_bin" | grep -F "$expected_interp"
    rm -rf "$WORK/libstdcxx-p1" "$test_cpp" "$test_bin"
}

build_stage1_m4() {
    local src
    src="$(extract_clean m4-1.4.21.tar.xz "$WORK/m4")"
    (cd "$src" && ./configure --prefix=/usr --host="$CRUOR_TRIPLET" --build="$(build-aux/config.guess)" && make -j"$BUILD_JOBS" && make DESTDIR="$LFS" install)
    rm -rf "$WORK/m4"
}

build_stage1_ncurses() {
    local src
    src="$(extract_clean ncurses-6.6.tar.gz "$WORK/ncurses")"
    (
        cd "$src"
        mkdir -p build && (cd build && ../configure --with-build-cc=gcc && make -C include && make -C progs tic)
        ./configure --prefix=/usr --host="$CRUOR_TRIPLET" --build="$(./config.guess)" \
            --mandir=/usr/share/man --with-manpage-format=normal --with-shared \
            --without-normal --with-cxx-shared --without-debug --without-ada \
            --disable-stripping AWK=gawk
        make -j"$BUILD_JOBS"
        make DESTDIR="$LFS" TIC_PATH="$(pwd)/build/progs/tic" install
        ln -sf libncursesw.so "$LFS/usr/lib/libncurses.so"
        sed -e 's/^#if.*XOPEN.*$/#if 1/' -i "$LFS/usr/include/curses.h"
    )
    rm -rf "$WORK/ncurses"
}

build_stage1_bash() {
    local src
    src="$(extract_clean bash-5.3.tar.gz "$WORK/bash")"
    (
        cd "$src"
        ./configure --prefix=/usr --build="$(support/config.guess)" --host="$CRUOR_TRIPLET" --without-bash-malloc
        make -j"$BUILD_JOBS"
        make DESTDIR="$LFS" install
        ln -sf bash "$LFS/usr/bin/sh"
    )
    rm -rf "$WORK/bash"
}

build_stage1_coreutils() {
    local src
    src="$(extract_clean coreutils-9.12.tar.xz "$WORK/coreutils")"
    (
        cd "$src"
        ./configure --prefix=/usr --host="$CRUOR_TRIPLET" --build="$(build-aux/config.guess)" \
            --enable-install-program=hostname --enable-no-install-program=kill,uptime
        make -j"$BUILD_JOBS"
        make DESTDIR="$LFS" install
    )
    rm -rf "$WORK/coreutils"
}

build_stage1_diffutils() {
    local src
    src="$(extract_clean diffutils-3.12.tar.xz "$WORK/diffutils")"
    (cd "$src" && gl_cv_func_strcasecmp_works=yes ./configure --prefix=/usr --host="$CRUOR_TRIPLET" --build="$(build-aux/config.guess)" && make -j"$BUILD_JOBS" && make DESTDIR="$LFS" install)
    rm -rf "$WORK/diffutils"
}

build_stage1_file() {
    local src
    src="$(extract_clean file-5.48.tar.gz "$WORK/file")"
    (
        cd "$src"
        mkdir -p build && (cd build && ../configure --disable-bzlib --disable-libseccomp --disable-xzlib --disable-zlib && make -j"$BUILD_JOBS")
        ./configure --prefix=/usr --host="$CRUOR_TRIPLET" --build="$(./config.guess)"
        make -j"$BUILD_JOBS" FILE_COMPILE="$(pwd)/build/src/file"
        make DESTDIR="$LFS" install
        rm -f "$LFS/usr/lib/libmagic.la"
    )
    rm -rf "$WORK/file"
}

build_stage1_findutils() {
    local src
    src="$(extract_clean findutils-4.11.0.tar.xz "$WORK/findutils")"
    (cd "$src" && gl_cv_func_strcasecmp_works=yes ./configure --prefix=/usr --localstatedir=/var/lib/locate --host="$CRUOR_TRIPLET" --build="$(build-aux/config.guess)" && make -j"$BUILD_JOBS" && make DESTDIR="$LFS" install)
    rm -rf "$WORK/findutils"
}

build_stage1_gawk() {
    local src
    src="$(extract_clean gawk-5.4.2.tar.xz "$WORK/gawk")"
    (cd "$src" && sed -i 's/extras//' Makefile.in && ./configure --prefix=/usr --host="$CRUOR_TRIPLET" --build="$(build-aux/config.guess)" && make -j"$BUILD_JOBS" && make DESTDIR="$LFS" install)
    rm -rf "$WORK/gawk"
}

build_stage1_grep() {
    local src
    src="$(extract_clean grep-3.12.tar.xz "$WORK/grep")"
    (cd "$src" && ./configure --prefix=/usr --host="$CRUOR_TRIPLET" --build="$(build-aux/config.guess)" && make -j"$BUILD_JOBS" && make DESTDIR="$LFS" install)
    rm -rf "$WORK/grep"
}

build_stage1_gzip() {
    local src
    src="$(extract_clean gzip-1.15.tar.xz "$WORK/gzip")"
    (cd "$src" && ./configure --prefix=/usr --host="$CRUOR_TRIPLET" && make -j"$BUILD_JOBS" && make DESTDIR="$LFS" install)
    rm -rf "$WORK/gzip"
}

build_stage1_make() {
    local src
    src="$(extract_clean make-4.4.1.tar.gz "$WORK/make")"
    (cd "$src" && CFLAGS="-O2 -std=gnu17" ./configure --prefix=/usr --without-guile --host="$CRUOR_TRIPLET" --build="$(build-aux/config.guess)" && make -j"$BUILD_JOBS" && make DESTDIR="$LFS" install)
    rm -rf "$WORK/make"
}

build_stage1_patch() {
    local src
    src="$(extract_clean patch-2.8.1.tar.xz "$WORK/patch")"
    (cd "$src" && ./configure --prefix=/usr --host="$CRUOR_TRIPLET" --build="$(build-aux/config.guess)" && make -j"$BUILD_JOBS" && make DESTDIR="$LFS" install)
    rm -rf "$WORK/patch"
}

build_stage1_sed() {
    local src
    src="$(extract_clean sed-4.10.tar.xz "$WORK/sed")"
    (cd "$src" && ./configure --prefix=/usr --host="$CRUOR_TRIPLET" --build="$(build-aux/config.guess)" && make -j"$BUILD_JOBS" && make DESTDIR="$LFS" install)
    rm -rf "$WORK/sed"
}

build_stage1_tar() {
    local src
    src="$(extract_clean tar-1.35.tar.xz "$WORK/tar")"
    (cd "$src" && CFLAGS="-O2 -std=gnu17" ./configure --prefix=/usr --host="$CRUOR_TRIPLET" --build="$(build-aux/config.guess)" && make -j"$BUILD_JOBS" && make DESTDIR="$LFS" install)
    rm -rf "$WORK/tar"
}

build_stage1_xz() {
    local src
    src="$(extract_clean xz-5.8.5.tar.xz "$WORK/xz")"
    (cd "$src" && ./configure --prefix=/usr --host="$CRUOR_TRIPLET" --build="$(build-aux/config.guess)" --disable-static --docdir=/usr/share/doc/xz && make -j"$BUILD_JOBS" && make DESTDIR="$LFS" install && rm -f "$LFS/usr/lib/liblzma.la")
    rm -rf "$WORK/xz"
}

build_stage1_zstd() {
    local src
    src="$(extract_clean zstd-1.6.0.tar.gz "$WORK/zstd")"
    (
        cd "$src"
        make -j"$BUILD_JOBS" CC="${CRUOR_TRIPLET}-gcc" AR="${CRUOR_TRIPLET}-ar" RANLIB="${CRUOR_TRIPLET}-ranlib" PREFIX=/usr
        make CC="${CRUOR_TRIPLET}-gcc" AR="${CRUOR_TRIPLET}-ar" RANLIB="${CRUOR_TRIPLET}-ranlib" PREFIX=/usr DESTDIR="$LFS" install
        rm -f "$LFS/usr/lib/libzstd.a"
    )
    rm -rf "$WORK/zstd"
}

build_binutils_pass2() {
    find "$LFS/usr/lib" -name '*.la' -delete || true
    local src
    src="$(extract_clean binutils-2.47.tar.xz "$WORK/binutils-p2")"
    sed -i 's/deplibs="\$add_dir \$deplibs"/deplibs="\$deplibs"/' "$src/ltmain.sh"
    mkdir -p "$src/build"
    (
        cd "$src/build"
        LDFLAGS="$LDFLAGS_LOWMEM" ../configure \
            --prefix=/usr \
            --build="$("$src/config.guess")" \
            --host="$CRUOR_TRIPLET" \
            --disable-nls \
            --enable-shared \
            --enable-gprofng=no \
            --disable-werror \
            --enable-64-bit-bfd \
            --enable-new-dtags \
            --enable-default-hash-style=gnu
        make -j"$BUILD_JOBS"
        make DESTDIR="$LFS" install
        rm -f "$LFS"/usr/lib/lib{bfd,ctf,ctf-nobfd,opcodes,sframe}.{a,la}
    )
    rm -rf "$WORK/binutils-p2"
}

build_gcc_pass2() {
    find "$LFS/usr/lib" -name '*.la' -delete || true
    local src
    src="$(extract_clean gcc-16.2.0.tar.xz "$WORK/gcc-p2")"
    tar -xf "$CRUOR_SRC_DIR/mpfr-4.2.2.tar.xz" -C "$src" && mv "$src/mpfr-4.2.2" "$src/mpfr"
    tar -xf "$CRUOR_SRC_DIR/gmp-6.3.0.tar.xz" -C "$src" && mv "$src/gmp-6.3.0" "$src/gmp"
    tar -xf "$CRUOR_SRC_DIR/mpc-1.4.1.tar.xz" -C "$src" && mv "$src/mpc-1.4.1" "$src/mpc"

    sed -e '/m64=/s/lib64/lib/' -i.orig "$src/gcc/config/i386/t-linux64"
    sed '/thread_header =/s/@.*@/gthr-posix.h/' -i "$src/libgcc/Makefile.in" "$src/libstdc++-v3/include/Makefile.in"

    mkdir -p "$src/build"
    (
        cd "$src/build"
        local p2_extra=()
        [ "$CRUOR_LIBC" = "musl" ] && p2_extra+=(--disable-symvers --disable-libitm)
        LDFLAGS="$LDFLAGS_LOWMEM" ../configure \
            --build="$("$src/config.guess")" \
            --host="$CRUOR_TRIPLET" \
            --target="$CRUOR_TRIPLET" \
            LDFLAGS_FOR_TARGET="-L$PWD/$CRUOR_TRIPLET/libgcc" \
            --prefix=/usr \
            --with-build-sysroot="$LFS" \
            --enable-default-pie \
            --enable-default-ssp \
            --disable-nls \
            --disable-multilib \
            --disable-libatomic \
            --disable-libgomp \
            --disable-libquadmath \
            --disable-libsanitizer \
            --disable-libssp \
            --disable-libvtv \
            "${p2_extra[@]}" \
            --enable-languages=c,c++
        make -j"$BUILD_JOBS"
        make DESTDIR="$LFS" install
        ln -sf gcc "$LFS/usr/bin/cc"
    )
    rm -rf "$WORK/gcc-p2"
}

run_step() {
    local name="$1" fn="$2"
    if step_done "$name"; then
        echo "[stage0] Skipping completed step: $name"
        return 0
    fi
    echo "[stage0] >>> Starting step: $name"
    "$fn"
    mark_done "$name"
}

"$CRUOR_ROOT/scripts/fetch-sources.sh" "$CRUOR_ROOT/scripts/sources-stage0.list"

run_step "00-layout" init_rootfs_layout
run_step "01-binutils-p1" build_binutils_pass1
run_step "02-gcc-p1" build_gcc_pass1
run_step "03-linux-headers" build_linux_headers
run_step "04-glibc-p1" build_libc_pass1
run_step "05-libstdcxx-p1" build_libstdcxx_pass1
run_step "06a-m4" build_stage1_m4
run_step "06b-ncurses" build_stage1_ncurses
run_step "06c-bash" build_stage1_bash
run_step "06d-coreutils" build_stage1_coreutils
run_step "06e-diffutils" build_stage1_diffutils
run_step "06f-file" build_stage1_file
run_step "06g-findutils" build_stage1_findutils
run_step "06h-gawk" build_stage1_gawk
run_step "06i-grep" build_stage1_grep
run_step "06j-gzip" build_stage1_gzip
run_step "06k-make" build_stage1_make
run_step "06l-patch" build_stage1_patch
run_step "06m-sed" build_stage1_sed
run_step "06n-tar" build_stage1_tar
run_step "06o-xz" build_stage1_xz
run_step "06p-zstd" build_stage1_zstd
run_step "07-binutils-p2" build_binutils_pass2
run_step "08-gcc-p2" build_gcc_pass2

echo "[stage0] Stage 0 + Stage 1 complete! Enter chroot via: ./cruor chroot"
