pkgname="xdg-desktop-portal"
pkgver="1.22.2"
pkgrel="1"
pkgdesc="Desktop integration portals for sandboxed applications"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc glib json-glib fuse3 gdk-pixbuf pipewire flatpak bubblewrap dbus"
depends_musl="musl glib json-glib fuse3 gdk-pixbuf pipewire flatpak bubblewrap dbus"

source="https://github.com/flatpak/xdg-desktop-portal/releases/download/${pkgver}/xdg-desktop-portal-${pkgver}.tar.xz"
sha256="f2e13b816eccca84d3986fc4cd7fd64234fdd2a2d13b45f76e6ccde30a257473"

prepare() {
    sed -i "s|dependency('gstreamer-pbutils-1.0')|dependency('', required: false)|" meson.build
    sed -i "s|dependencies: \[gst_pbutils_dep\]|dependencies: [glib_dep, gio_unix_dep]|" src/meson.build
    cat > src/validate-sound.c <<'EOF'
#include <errno.h>
#include <fcntl.h>
#include <gio/gio.h>
#include <glib.h>
#include <glib/gstdio.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

static char *opt_path = NULL;
static int opt_fd = -1;
static gboolean opt_sandbox = FALSE;

static GOptionEntry entries[] = {
  { "path", 0, 0, G_OPTION_ARG_FILENAME, &opt_path, "Path", "PATH" },
  { "fd", 0, 0, G_OPTION_ARG_INT, &opt_fd, "FD", "FD" },
  { "sandbox", 0, 0, G_OPTION_ARG_NONE, &opt_sandbox, "Sandbox", NULL },
  { NULL }
};

int main(int argc, char *argv[]) {
    g_autoptr(GOptionContext) ctx = g_option_context_new(NULL);
    g_autoptr(GError) err = NULL;
    g_option_context_add_main_entries(ctx, entries, NULL);
    if (!g_option_context_parse(ctx, &argc, &argv, &err))
        return 1;
    int fd = opt_fd;
    if (opt_path)
        fd = g_open(opt_path, O_RDONLY, 0);
    if (fd < 0)
        return 1;
    unsigned char buf[64];
    ssize_t n = read(fd, buf, sizeof(buf));
    if (n < 12)
        return 1;
    const char *fmt = NULL;
    if (memcmp(buf, "RIFF", 4) == 0 && memcmp(buf + 8, "WAVE", 4) == 0)
        fmt = "wav/pcm";
    else if (memcmp(buf, "OggS", 4) == 0)
        fmt = memmem(buf, (size_t)n, "OpusHead", 8) ? "ogg/opus" : "ogg/vorbis";
    if (!fmt)
        return 1;
    g_autoptr(GKeyFile) kf = g_key_file_new();
    g_key_file_set_string(kf, "Sound Validator", "format", fmt);
    g_autofree char *out = g_key_file_to_data(kf, NULL, NULL);
    fputs(out, stdout);
    return 0;
}
EOF
}

build() {
    rm -rf build
    meson setup build \
        --prefix=/usr \
        --libdir=lib \
        --buildtype=release \
        -Dsystemd=disabled \
        -Dgudev=disabled \
        -Dgeoclue=disabled \
        -Dtests=disabled \
        -Ddocumentation=disabled \
        -Dman-pages=disabled \
        -Dflatpak-interfaces=enabled
    meson compile -C build -j"$BUILD_JOBS"
}

package() {
    DESTDIR="$PKGDIR" meson install -C build
    rm -rf "$PKGDIR/usr/lib/systemd"
}
