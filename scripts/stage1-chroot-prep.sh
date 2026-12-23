#!/usr/bin/env bash
set -euo pipefail

# Запускается ВНУТРИ чистого Stage 1 chroot (/cruor смонтирован в корень проекта)
if [ ! -d "/cruor/profiles" ]; then
    echo "ERROR: must run inside CruorLinux chroot (/cruor not found)" >&2
    exit 1
fi

CRUOR_ROOT="/cruor"
source "$CRUOR_ROOT/profiles/common.env"
source "$CRUOR_ROOT/profiles/${CRUOR_LIBC:-glibc}-${CRUOR_ARCH:-x86_64}.env"

STAMPS="$CRUOR_BUILD_DIR/stamps-stage1b-${CRUOR_LIBC}"
WORK="$CRUOR_BUILD_DIR/stage1b-work-${CRUOR_LIBC}"
mkdir -p "$CRUOR_WORK_TMP" "$STAMPS" "$WORK"

export PATH="/usr/bin"
export LC_ALL="C"

extract_clean() {
    local archive="$1" dest="$2"
    rm -rf "$dest"
    mkdir -p "$dest"
    tar --no-same-owner -xf "$CRUOR_SRC_DIR/$archive" -C "$dest"
    find "$dest" -mindepth 1 -maxdepth 1 -type d | head -n1
}

step() {
    local name="$1"
    shift
    if [ -f "$STAMPS/$name.done" ]; then
        echo "[stage1b] Skipping completed: $name"
        return 0
    fi
    echo "[stage1b] >>> Building $name in clean chroot..."
    "$@"
    ldconfig || true
    touch "$STAMPS/$name.done"
    echo "[stage1b] === DONE: $name ==="
}

b_zlib_ng() {
    local s; s="$(extract_clean 2.3.3.tar.gz "$WORK/zlib-ng")"
    (cd "$s" && ./configure --prefix=/usr --libdir=/usr/lib --zlib-compat && make -j"$BUILD_JOBS" && make install)
    rm -rf "$WORK/zlib-ng"
}

b_pkgconf() {
    local s; s="$(extract_clean pkgconf-3.0.11.tar.xz "$WORK/pkgconf")"
    (cd "$s" && ./configure --prefix=/usr --libdir=/usr/lib --disable-static && make -j"$BUILD_JOBS" && make install && ln -sfn pkgconf /usr/bin/pkg-config)
    rm -rf "$WORK/pkgconf"
}

b_bison() {
    local s; s="$(extract_clean bison-3.8.2.tar.xz "$WORK/bison")"
    (cd "$s" && ./configure --prefix=/usr && make -j"$BUILD_JOBS" && make install)
    rm -rf "$WORK/bison"
}

b_flex() {
    local s; s="$(extract_clean flex-2.7.24.tar.gz "$WORK/flex")"
    (cd "$s" && ./configure --prefix=/usr --disable-static && make -j"$BUILD_JOBS" && make install && ln -sfn flex /usr/bin/lex)
    rm -rf "$WORK/flex"
}

b_bc() {
    local s; s="$(extract_clean bc-7.0.3.tar.gz "$WORK/bc")"
    (cd "$s" && CC=gcc CFLAGS="${CFLAGS:-} -std=gnu17" ./configure.sh --prefix=/usr -G -O3 -H && make -j"$BUILD_JOBS" && make install)
    rm -rf "$WORK/bc"
}

b_gperf() {
    local s; s="$(extract_clean gperf-3.3.tar.gz "$WORK/gperf")"
    (cd "$s" && ./configure --prefix=/usr && make -j"$BUILD_JOBS" && make install)
    rm -rf "$WORK/gperf"
}

b_libffi() {
    local s; s="$(extract_clean libffi-3.8.3.tar.gz "$WORK/libffi")"
    (cd "$s" && ./configure --prefix=/usr --libdir=/usr/lib --disable-static --with-gcc-arch=x86-64-v2 && make -j"$BUILD_JOBS" && make install)
    rm -rf "$WORK/libffi"
}

b_expat() {
    local s; s="$(extract_clean expat-2.11.0.tar.gz "$WORK/expat")"
    (cd "$s" && ./configure --prefix=/usr --libdir=/usr/lib --disable-static && make -j"$BUILD_JOBS" && make install)
    rm -rf "$WORK/expat"
}

b_perl() {
    local s; s="$(extract_clean perl-5.44.0.tar.xz "$WORK/perl")"
    (cd "$s" && sh Configure -des -Dprefix=/usr -Dvendorprefix=/usr -Dprivlib=/usr/lib/perl5/core_perl -Darchlib=/usr/lib/perl5/core_perl -Dsitelib=/usr/lib/perl5/site_perl -Dsitearch=/usr/lib/perl5/site_perl -Dvendorlib=/usr/lib/perl5/vendor_perl -Dvendorarch=/usr/lib/perl5/vendor_perl -Duseshrplib -Dusethreads && make -j"$BUILD_JOBS" && make install)
    rm -rf "$WORK/perl"
}

b_libxcrypt() {
    local s; s="$(extract_clean libxcrypt-4.5.2.tar.xz "$WORK/libxcrypt")"
    (cd "$s" && ./configure --prefix=/usr --libdir=/usr/lib --enable-hashes=strong,glibc --enable-obsolete-api=no --disable-static --disable-failure-tokens --disable-werror && make -j"$BUILD_JOBS" && make install)
    rm -rf "$WORK/libxcrypt"
}

b_openssl() {
    local s; s="$(extract_clean openssl-3.5.10.tar.gz "$WORK/openssl")"
    (cd "$s" && ./Configure linux-x86_64 --prefix=/usr --openssldir=/etc/ssl --libdir=lib shared zlib-dynamic && make -j"$BUILD_JOBS" && make install_sw install_ssldirs)
    rm -rf "$WORK/openssl"
}

b_readline() {
    local s; s="$(extract_clean readline-8.3.tar.gz "$WORK/readline")"
    (cd "$s" && ./configure --prefix=/usr --libdir=/usr/lib --disable-static --with-curses && make -j"$BUILD_JOBS" SHLIB_LIBS="-lncursesw" && make install)
    rm -rf "$WORK/readline"
}

b_python() {
    local s; s="$(extract_clean Python-3.14.11.tar.xz "$WORK/python")"
    (cd "$s" && ./configure --prefix=/usr --enable-shared --with-system-expat --without-ensurepip --disable-test-modules && make -j"$BUILD_JOBS" && make install && ln -sfn python3 /usr/bin/python)
    rm -rf "$WORK/python"
}

b_bzip2() {
    local s; s="$(extract_clean bzip2-1.0.8.tar.gz "$WORK/bzip2")"
    (
        cd "$s"
        make -f Makefile-libbz2_so -j"$BUILD_JOBS" CFLAGS="${CFLAGS:-} -fPIC -D_FILE_OFFSET_BITS=64"
        make clean
        make -j"$BUILD_JOBS" CFLAGS="${CFLAGS:-} -D_FILE_OFFSET_BITS=64" bzip2 bzip2recover
        install -Dm755 bzip2-shared /usr/bin/bzip2
        ln -sfn bzip2 /usr/bin/bunzip2
        ln -sfn bzip2 /usr/bin/bzcat
        install -Dm755 libbz2.so.1.0.8 /usr/lib/libbz2.so.1.0.8
        ln -sfn libbz2.so.1.0.8 /usr/lib/libbz2.so.1.0
        ln -sfn libbz2.so.1.0 /usr/lib/libbz2.so
        install -Dm644 bzlib.h /usr/include/bzlib.h
    )
    rm -rf "$WORK/bzip2"
}

b_musl_compat() {
    local s
    s="$(extract_clean argp-standalone-1.4.1.tar.gz "$WORK/argp")"
    (
        cd "$s"
        cat > config.h <<'EOF'
#define _GNU_SOURCE 1
#define HAVE_ALLOCA_H 1
#define HAVE_ASPRINTF 1
#define HAVE_DECL_PROGRAM_INVOCATION_NAME 1
#define HAVE_DECL_PROGRAM_INVOCATION_SHORT_NAME 1
#define HAVE_FLOCKFILE 1
#define HAVE_LIMITS_H 1
#define HAVE_MALLOC_H 1
#define HAVE_MEMPCPY 1
#define HAVE_PUTC_UNLOCKED 1
#define HAVE_STRCHRNUL 1
#define HAVE_STRDUP 1
#define HAVE_STRERROR 1
#define HAVE_STRNDUP 1
#define HAVE_UNISTD_H 1
EOF
        local objs=""
        for f in argp-ba.c argp-eexst.c argp-fmtstream.c argp-help.c argp-parse.c argp-pv.c argp-pvh.c; do
            gcc ${CFLAGS:- -O2 -pipe} -fPIC -DHAVE_CONFIG_H -D_GNU_SOURCE -I. -c "$f" -o "${f%.c}.o"
            objs="$objs ${f%.c}.o"
        done
        ar rcs /usr/lib/libargp.a $objs
        gcc -shared -Wl,-soname,libargp.so.0 -o /usr/lib/libargp.so.0 $objs
        ln -sfn libargp.so.0 /usr/lib/libargp.so
        install -Dm644 argp.h /usr/include/argp.h
    )
    rm -rf "$WORK/argp"

    s="$(extract_clean musl-fts-1.2.7.tar.gz "$WORK/fts")"
    (
        cd "$s"
        cat > config.h <<'EOF'
#define HAVE_ASSERT_H 1
#define HAVE_DIRENT_H 1
#define HAVE_DIRFD 1
#define HAVE_ERRNO_H 1
#define HAVE_FCNTL_H 1
#define HAVE_STDLIB_H 1
#define HAVE_STRING_H 1
#define HAVE_SYS_PARAM_H 1
#define HAVE_SYS_STAT_H 1
#define HAVE_UNISTD_H 1
#define HAVE_DECL_MAX 1
#define HAVE_DECL_UINTMAX_MAX 1
EOF
        gcc ${CFLAGS:- -O2 -pipe} -fPIC -DHAVE_CONFIG_H -I. -c fts.c -o fts.o
        ar rcs /usr/lib/libfts.a fts.o
        gcc -shared -Wl,-soname,libfts.so.0 -o /usr/lib/libfts.so.0 fts.o
        ln -sfn libfts.so.0 /usr/lib/libfts.so
        install -Dm644 fts.h /usr/include/fts.h
    )
    rm -rf "$WORK/fts"

    s="$(extract_clean musl-obstack-1.2.3.tar.gz "$WORK/obstack")"
    (
        cd "$s"
        cat > config.h <<'EOF'
#define HAVE_INTTYPES_H 1
#define HAVE_STDDEF_H 1
#define HAVE_STDINT_H 1
#define HAVE_STDIO_H 1
EOF
        gcc ${CFLAGS:- -O2 -pipe} -fPIC -DHAVE_CONFIG_H -I. -c obstack.c -o obstack.o
        gcc ${CFLAGS:- -O2 -pipe} -fPIC -DHAVE_CONFIG_H -I. -c obstack_printf.c -o obstack_printf.o
        ar rcs /usr/lib/libobstack.a obstack.o obstack_printf.o
        gcc -shared -Wl,-soname,libobstack.so.1 -o /usr/lib/libobstack.so.1 obstack.o obstack_printf.o
        ln -sfn libobstack.so.1 /usr/lib/libobstack.so
        install -Dm644 obstack.h /usr/include/obstack.h
    )
    rm -rf "$WORK/obstack"
}

b_elfutils() {
    local s; s="$(extract_clean elfutils-0.197.tar.bz2 "$WORK/elfutils")"
    local extra_libs=()
    [ "$CRUOR_LIBC" = "musl" ] && extra_libs+=(LIBS="-largp -lfts -lobstack")
    (cd "$s" && CFLAGS="${CFLAGS:-} -Wno-error" ./configure --prefix=/usr --libdir=/usr/lib --disable-debuginfod --enable-libdebuginfod=dummy "${extra_libs[@]}" && make -j"$BUILD_JOBS" -C lib && make -j"$BUILD_JOBS" -C libelf && make -C libelf install && install -Dm644 config/libelf.pc /usr/lib/pkgconfig/libelf.pc && rm -f /usr/lib/libelf.a)
    rm -rf "$WORK/elfutils"
}

b_texinfo() {
    local s; s="$(extract_clean texinfo-7.3.tar.xz "$WORK/texinfo")"
    (cd "$s" && ./configure --prefix=/usr && make -j"$BUILD_JOBS" && make install)
    rm -rf "$WORK/texinfo"
}

b_gettext() {
    local s; s="$(extract_clean gettext-1.0.tar.xz "$WORK/gettext")"
    if [ "$CRUOR_LIBC" = "musl" ]; then
        cp -a /usr/include/libintl.h "$WORK/musl-libintl.h.bak"
        (cd "$s" && ./configure --prefix=/usr --libdir=/usr/lib --disable-shared --disable-nls --without-included-gettext && make -j"$BUILD_JOBS" && make install)
        cp -a "$WORK/musl-libintl.h.bak" /usr/include/libintl.h
        rm -f /usr/lib/libintl* "$WORK/musl-libintl.h.bak"
    else
        (cd "$s" && ./configure --prefix=/usr --libdir=/usr/lib --disable-static && make -j"$BUILD_JOBS" && make install)
    fi
    rm -rf "$WORK/gettext"
}

b_libcap() {
    local s; s="$(extract_clean libcap-2.78.tar.xz "$WORK/libcap")"
    (cd "$s" && make -j"$BUILD_JOBS" prefix=/usr lib=lib && make prefix=/usr lib=lib RAISE_SETFCAP=no install)
    rm -rf "$WORK/libcap"
}

b_util_linux_libs() {
    local s; s="$(extract_clean util-linux-2.42.4.tar.xz "$WORK/util-linux-libs")"
    (cd "$s" && ./configure --prefix=/usr --libdir=/usr/lib --bindir=/usr/bin --sbindir=/usr/bin --runstatedir=/run --disable-chfn-chsh --disable-login --disable-nologin --disable-su --disable-setpriv --disable-runuser --disable-pylibmount --disable-static --disable-makeinstall-chown --without-python --without-systemd --without-systemdsystemunitdir && make -j"$BUILD_JOBS" && make install)
    rm -rf "$WORK/util-linux-libs"
}

step 01-zlib-ng b_zlib_ng
step 02-pkgconf b_pkgconf
step 03-bison b_bison
step 04-flex b_flex
step 05-bc b_bc
step 06-gperf b_gperf
step 07-libffi b_libffi
step 08-expat b_expat
step 09-perl b_perl
step 10-libxcrypt b_libxcrypt
step 11-openssl b_openssl
step 12-readline b_readline
step 13-python b_python
step 13a-bzip2 b_bzip2
if [ "$CRUOR_LIBC" = "musl" ]; then
    step 13b-musl-compat b_musl_compat
fi
step 14-elfutils b_elfutils
step 15-texinfo b_texinfo
step 16-gettext b_gettext
step 17-libcap b_libcap
step 18-util-linux b_util_linux_libs

ldconfig
echo "[stage1b] Chroot build environment ready: python3=$(python3 --version), gcc=$(gcc --version | head -n1)"
