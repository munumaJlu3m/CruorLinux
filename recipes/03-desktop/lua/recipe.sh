pkgname="lua"
pkgver="5.4.8"
pkgrel="1"
pkgdesc="Powerful, lightweight embeddable scripting language (for WirePlumber)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc readline"
depends_musl="musl readline"
triggers="ldconfig"

source="https://www.lua.org/ftp/lua-${pkgver}.tar.gz"
sha256="4f18ddae154e793e46eeab727c59ef1c0c0c2b744e7b94219710d76f530629ae"

build() {
    sed -i 's|^#define LUA_ROOT\s*"/usr/local/"|#define LUA_ROOT "/usr/"|' src/luaconf.h
    make -C src linux-readline CC="${CC:-gcc}" \
        MYCFLAGS="-fPIC ${CFLAGS} -DLUA_USE_LINUX -DLUA_USE_READLINE" \
        MYLDFLAGS="${LDFLAGS}" \
        MYLIBS="-Wl,-E -ldl -lreadline" \
        -j"$BUILD_JOBS"
    # Build shared liblua.so.5.4 for WirePlumber
    local objs
    objs="$(echo src/*.o | sed 's|src/lua.o||g; s|src/luac.o||g')"
    "${CC:-gcc}" -shared -Wl,-soname,liblua.so.5.4 -o liblua.so.${pkgver} $objs -lm -ldl ${LDFLAGS}
}

package() {
    make INSTALL_TOP="$PKGDIR/usr" install
    install -Dm755 liblua.so.${pkgver} "$PKGDIR/usr/lib/liblua.so.${pkgver}"
    ln -sf liblua.so.${pkgver} "$PKGDIR/usr/lib/liblua.so.5.4"
    ln -sf liblua.so.${pkgver} "$PKGDIR/usr/lib/liblua.so"
    install -d "$PKGDIR/usr/lib/pkgconfig"
    cat > "$PKGDIR/usr/lib/pkgconfig/lua5.4.pc" <<EOF
prefix=/usr
exec_prefix=\${prefix}
libdir=\${prefix}/lib
includedir=\${prefix}/include

Name: Lua
Description: An Extensible Extension Language
Version: ${pkgver}
Libs: -L\${libdir} -llua -lm -ldl
Cflags: -I\${includedir}
EOF
    ln -sf lua5.4.pc "$PKGDIR/usr/lib/pkgconfig/lua.pc"
}
