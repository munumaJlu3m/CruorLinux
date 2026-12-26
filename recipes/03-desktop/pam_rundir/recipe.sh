pkgname="pam_rundir"
pkgver="1.0.0"
pkgrel="2"
pkgdesc="PAM module to create and manage XDG_RUNTIME_DIR without elogind/systemd"
pkgtype="source"
arch="x86_64"
libc_support="glibc musl"
multilib="no"
depends="glibc linux-pam"
depends_musl="musl linux-pam"

source="pam_rundir-43e71edf8474.tar.gz::https://github.com/jjk-jacky/pam_rundir/archive/43e71edf8474b28e5006b615e2f6740b66d78443.tar.gz"
sha256="24266ed707aa0b99ff4fdc5bb28f8dad1dd910920f34718797a07e05536042c1"

prepare() {
    python3 - <<'PY'
p = "pam_rundir.c"
txt = open(p, encoding="utf-8").read()
old = """        /* set euid so if we do create the dir, it is own by the user */
        if (seteuid (pw->pw_uid) < 0)
        {
            r = -1;
            goto done;
        }
        if (mkdir (file, S_IRWXU) == 0 || errno == EEXIST)
        {
            l = strlen (file);
            char buf[sizeof (VAR_NAME) + 1 + l];

            memcpy (buf, VAR_NAME, sizeof (VAR_NAME) - 1);
            buf[sizeof (VAR_NAME) - 1] = '=';
            memcpy (buf + sizeof (VAR_NAME), file, l + 1);

            pam_putenv (pamh, buf);
        }
        /* restore */
        if (seteuid (0) < 0)
        {
            r = -1;
            goto done;
        }"""
new = """        if (mkdir (file, S_IRWXU) == 0 || errno == EEXIST)
        {
            struct stat st;
            if (lstat (file, &st) != 0 || !S_ISDIR (st.st_mode))
            {
                r = -1;
                goto done;
            }
            if (st.st_uid != pw->pw_uid || st.st_gid != pw->pw_gid)
            {
                if (chown (file, pw->pw_uid, pw->pw_gid) < 0)
                {
                    r = -1;
                    goto done;
                }
            }
            chmod (file, S_IRWXU);
            l = strlen (file);
            char buf[sizeof (VAR_NAME) + 1 + l];

            memcpy (buf, VAR_NAME, sizeof (VAR_NAME) - 1);
            buf[sizeof (VAR_NAME) - 1] = '=';
            memcpy (buf + sizeof (VAR_NAME), file, l + 1);

            pam_putenv (pamh, buf);
        }
        else
        {
            r = -1;
            goto done;
        }"""
assert old in txt, "pam_rundir.c snippet not found"
txt = txt.replace(old, new, 1)
txt = txt.replace("if (errno = EINTR)", "if (errno == EINTR)", 1)
open(p, "w", encoding="utf-8").write(txt)
PY
}

build() {
    ./configure \
        --prefix=/usr \
        --securedir=/usr/lib/security \
        --with-parentdir=/run/user
    make pam_rundir.so CC="${CC:-gcc}"
}

package() {
    install -Dm755 pam_rundir.so "$PKGDIR/usr/lib/security/pam_rundir.so"
}
