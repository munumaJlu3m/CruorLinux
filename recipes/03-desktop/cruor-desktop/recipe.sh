pkgname="cruor-desktop"
pkgver="0.1"
pkgrel="10"
pkgdesc="CruorLinux desktop base stack"
pkgtype="repack"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="seatd dbus iwd bluez linux-pam pam_rundir ly wlroots xorg-xwayland mesa pipewire wireplumber alsa-lib foot fuzzel fastfetch dejavu-fonts wl-clipboard grim slurp brightnessctl mako swaylock xdg-desktop-portal xdg-desktop-portal-wlr flatpak cruor-aur"
depends_musl="seatd dbus iwd bluez linux-pam pam_rundir ly wlroots xorg-xwayland mesa pipewire wireplumber alsa-lib foot fuzzel fastfetch dejavu-fonts wl-clipboard grim slurp brightnessctl mako swaylock xdg-desktop-portal xdg-desktop-portal-wlr flatpak"

source=""
sha256=""

package() {
    install -d "$PKGDIR/etc/xdg/labwc" "$PKGDIR/etc/skel/.config/labwc" "$PKGDIR/usr/bin"

    cat > "$PKGDIR/etc/xdg/labwc/autostart" <<'EOF'
# Audio and notifications run only inside the desktop session
/usr/bin/pipewire >/dev/null 2>&1 &
sleep 0.2
/usr/bin/pipewire-pulse >/dev/null 2>&1 &
/usr/bin/wireplumber >/dev/null 2>&1 &
/usr/bin/mako >/dev/null 2>&1 &
EOF

    cat > "$PKGDIR/etc/xdg/labwc/rc.xml" <<'EOF'
<?xml version="1.0"?>
<labwc_config>
  <core>
    <gap>0</gap>
    <adaptiveSync>no</adaptiveSync>
    <reuseOutputMode>yes</reuseOutputMode>
  </core>
  <keyboard>
    <default />
    <keybind key="A-Return"><action name="Execute" command="foot" /></keybind>
    <keybind key="A-d"><action name="Execute" command="fuzzel" /></keybind>
    <keybind key="A-F4"><action name="Close" /></keybind>
    <keybind key="A-S-e"><action name="Exit" /></keybind>
  </keyboard>
</labwc_config>
EOF

    cat > "$PKGDIR/etc/xdg/labwc/menu.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<openbox_menu>
  <menu id="root-menu" label="CruorLinux">
    <item label="Terminal (foot)"><action name="Execute" command="foot" /></item>
    <item label="Launcher (fuzzel)"><action name="Execute" command="fuzzel" /></item>
    <item label="XWayland Test (xeyes)"><action name="Execute" command="xeyes" /></item>
    <separator />
    <item label="Exit Wayland"><action name="Exit" /></item>
  </menu>
</openbox_menu>
EOF

    cp -a "$PKGDIR/etc/xdg/labwc/autostart" "$PKGDIR/etc/skel/.config/labwc/"
    cp -a "$PKGDIR/etc/xdg/labwc/rc.xml" "$PKGDIR/etc/skel/.config/labwc/"
    cp -a "$PKGDIR/etc/xdg/labwc/menu.xml" "$PKGDIR/etc/skel/.config/labwc/"

    install -d "$PKGDIR/etc/skel/.config/cruor-wm" "$PKGDIR/etc/skel/.config/foot" "$PKGDIR/etc/skel/.config/fuzzel" "$PKGDIR/etc/skel/.config/fastfetch"
    if [ -x /usr/bin/cruor-theme ]; then
        HOME="$PKGDIR/etc/skel" XDG_CONFIG_HOME="$PKGDIR/etc/skel/.config" /usr/bin/cruor-theme crimson-noir >/dev/null 2>&1 || true
    fi
    if [ -f /usr/share/cruor-wm/cruorwm.conf ]; then
        cp -f /usr/share/cruor-wm/cruorwm.conf "$PKGDIR/etc/skel/.config/cruor-wm/cruorwm.conf"
    fi

    cat > "$PKGDIR/etc/skel/.bash_profile" <<'EOF'
[ -f ~/.bashrc ] && . ~/.bashrc
EOF

    cat > "$PKGDIR/etc/skel/.bashrc" <<'EOF'
export PATH="/usr/local/bin:/usr/bin"
PS1='\u@\h:\w\$ '
if [ -z "${LANG:-}" ] || [ "$LANG" = "C" ]; then
    export LANG="C.UTF-8"
fi
case $- in
    *i*) ;;
    *) return ;;
esac
if [ -z "${CRUOR_NO_FETCH:-}" ] && [ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ] && [ "${TERM:-}" != "dumb" ]; then
    if command -v fastfetch >/dev/null 2>&1; then
        fastfetch
    fi
fi
EOF

    cat > "$PKGDIR/usr/bin/cruor-wayland" <<'EOF'
#!/bin/sh
if [ -z "${XDG_RUNTIME_DIR:-}" ]; then
    export XDG_RUNTIME_DIR="/run/user/$(id -u)"
    if [ ! -d "$XDG_RUNTIME_DIR" ]; then
        if ! (mkdir -p "$XDG_RUNTIME_DIR" && chmod 0700 "$XDG_RUNTIME_DIR") 2>/dev/null; then
            export XDG_RUNTIME_DIR="/tmp/cruor-runtime-$(id -u)"
            mkdir -p "$XDG_RUNTIME_DIR"
            chmod 0700 "$XDG_RUNTIME_DIR"
        fi
    fi
fi
if [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ] && command -v dbus-run-session >/dev/null 2>&1; then
    exec dbus-run-session -- /usr/bin/labwc "$@"
fi
exec /usr/bin/labwc "$@"
EOF
    chmod 0755 "$PKGDIR/usr/bin/cruor-wayland"
}
