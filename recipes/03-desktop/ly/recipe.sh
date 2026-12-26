pkgname="ly"
pkgver="0.6.0"
pkgrel="7"
conffiles="etc/ly/config.ini"
pkgdesc="Lightweight TUI display manager in C (PAM + Wayland/X11, zero elogind)"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc linux-pam pam_rundir libxcb"
depends_musl="musl linux-pam pam_rundir libxcb"

source="ly-${pkgver}.tar.gz::https://github.com/fairyglade/ly/archive/refs/tags/v${pkgver}.tar.gz \
ly-argoat-e1844c4c94b7.tar.gz::https://github.com/nullgemm/argoat/archive/e1844c4c94b70bb351ec2bd2ac6bb320ee793d8f.tar.gz \
ly-configator-8cec1786196a.tar.gz::https://github.com/nullgemm/configator/archive/8cec1786196ae6f6a8b35e66181277457f2a2bb2.tar.gz \
ly-dragonfail-15bd3299bf3e.tar.gz::https://github.com/nullgemm/dragonfail/archive/15bd3299bf3e49bd6734bff385cb0392cd2fa502.tar.gz \
ly-termbox_next-d961a8122210.tar.gz::https://github.com/nullgemm/termbox_next/archive/d961a8122210010e7c2c8f201e61170c13d319b4.tar.gz"
sha256="10b3777f49e0a9370efe5132b3c6618294330700a14a659ee66b5bf313f4baae \
6d6a5291c80a70438fd35637c6b788921282e64a701286aec90555c735a4d411 \
2067100f9779eceb5abefa9402ed56546314ca5ad6b3d5156d3e1eb46c853679 \
e01f2beddbe69c76dac08b9653259514db0a01fc72fa154f284f330cf1577501 \
9010ff0b90e65f01d900d6780a4f418a30ab14be2040f977bc5848c02161467f"

prepare() {
    cd "$SRCDIR/ly-${pkgver}"
    for sub in argoat configator dragonfail termbox_next; do
        rm -rf "sub/$sub"
        cp -a "$SRCDIR/${sub}-"* "sub/$sub"
    done
    # Ensure clean C99 compilation without -Werror under GCC 16 and put cruorwm first by default
    sed -i 's/-Werror=vla//g' makefile
    sed -i 's/-Werror//g; s/-D_XOPEN_SOURCE\b/-D_XOPEN_SOURCE=700/g' sub/termbox_next/makefile
    sed -i 's|$(shell git describe[^)]*)|v0.6.0|g' makefile
    python3 - <<'PY'
p = "src/utils.c"
txt = open(p).read()
needle = "desktop_crawl(target, config.xsessions, DS_XORG);"
hook = """desktop_crawl(target, config.xsessions, DS_XORG);
    for (uint16_t i = 0; i < target->len; ++i) {
        if (target->list[i] && strstr(target->list[i], "cruorwm") != NULL) {
            target->cur = i;
            break;
        }
    }"""
assert needle in txt
open(p, "w").write(txt.replace(needle, hook, 1))

dp = "src/draw.c"
dtxt = open(dp).read()

old_desk = """void draw_desktop(struct desktop* target)
{
	uint16_t len = strlen(target->list[target->cur]);

	if (len > (target->visible_len - 3))
	{
		len = target->visible_len - 3;
	}

	tb_change_cell(
		target->x,
		target->y,
		'<',
		config.fg,
		config.bg);

	tb_change_cell(
		target->x + target->visible_len - 1,
		target->y,
		'>',
		config.fg,
		config.bg);

	for (uint16_t i = 0; i < len; ++ i)
	{
		tb_change_cell(
			target->x + i + 2,
			target->y,
			target->list[target->cur][i],
			config.fg,
			config.bg);
	}
}"""

new_desk = """void draw_desktop(struct desktop* target)
{
	uint16_t len = strlen(target->list[target->cur]);
	if (len > (target->visible_len - 4))
	{
		len = target->visible_len - 4;
	}
	uint16_t total = len + 4;
	uint16_t start_x = (uint16_t)(target->x - 6 + ((target->visible_len + 6 - total) / 2));
	if (start_x < 2) start_x = target->x;

	tb_change_cell(start_x, target->y, '<', config.fg, config.bg);
	tb_change_cell(start_x + 1, target->y, ' ', config.fg, config.bg);
	for (uint16_t i = 0; i < len; ++i)
	{
		tb_change_cell(start_x + 2 + i, target->y, target->list[target->cur][i], config.fg, config.bg);
	}
	tb_change_cell(start_x + 2 + len, target->y, ' ', config.fg, config.bg);
	tb_change_cell(start_x + 3 + len, target->y, '>', config.fg, config.bg);
}"""
assert old_desk in dtxt
dtxt = dtxt.replace(old_desk, new_desk, 1)
open(dp, "w").write(dtxt)

ip = "src/inputs.c"
itxt = open(ip).read()
itxt = itxt.replace("tb_set_cursor(target->x + 2, target->y);", "tb_set_cursor(target->x, target->y);", 1)
open(ip, "w").write(itxt)
PY
}

build() {
    cd "$SRCDIR/ly-${pkgver}"
    make CC="${CC:-gcc}" FLAGS="-std=c99 -D_DEFAULT_SOURCE -D_XOPEN_SOURCE=700 -DLY_VERSION=\\\"v${pkgver}\\\" -DDATADIR=\\\"/etc/ly\\\" ${CFLAGS}"
}

package() {
    cd "$SRCDIR/ly-${pkgver}"
    install -d "$PKGDIR/usr/bin" "$PKGDIR/etc/ly/lang" "$PKGDIR/etc/pam.d"
    install -m755 bin/ly "$PKGDIR/usr/bin/ly"
    install -m755 res/xsetup.sh "$PKGDIR/etc/ly/xsetup.sh"
    install -m755 res/wsetup.sh "$PKGDIR/etc/ly/wsetup.sh"
    cat >> "$PKGDIR/etc/ly/wsetup.sh" <<'EOF'
# Start isolated per-session D-Bus if not already running (cruor-desktop: PipeWire, browsers, Steam)
EOF
    sed -i 's|^exec "\$@"|if [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ] \&\& command -v dbus-run-session >/dev/null 2>\&1; then\n    exec dbus-run-session -- "$@"\nfi\nexec "$@"|' "$PKGDIR/etc/ly/wsetup.sh"
    install -m644 res/lang/* "$PKGDIR/etc/ly/lang/"
    install -m644 res/pam.d/ly "$PKGDIR/etc/pam.d/ly"
    cat > "$PKGDIR/etc/ly/config.ini" <<'EOF'
animate = false
bg = 0
fg = 8
margin_box_h = 3
margin_box_v = 1
input_len = 26
hide_borders = false
load = true
save = true
save_file = /etc/ly/save
shutdown_cmd = /usr/bin/poweroff
restart_cmd = /usr/bin/reboot
tty = 2
console_dev = /dev/tty0
wayland_cmd = /etc/ly/wsetup.sh
waylandsessions = /usr/share/wayland-sessions
xsessions = /usr/share/xsessions
x_cmd = /usr/bin/X
xsetup_cmd = /etc/ly/xsetup.sh
path = /usr/bin
EOF
}
