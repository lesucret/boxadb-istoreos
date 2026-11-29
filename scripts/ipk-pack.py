#!/usr/bin/env python3
# Pack an opkg .ipk: outer gzip tar holding ./debian-binary + ./control.tar.gz
# + ./data.tar.gz. Forces USTAR and normalizes ownership to root:root so macOS
# bsdtar PAX headers and AppleDouble sidecars never enter the archive (they make
# opkg report a successful install that lays down zero files).
import sys, os, tarfile, tempfile

SKIP_DIRS = {'PaxHeader'}

def skipped(name):
    return name.startswith('._') or name in SKIP_DIRS

def add_file(tf, path, arcname, mode=None):
    ti = tf.gettarinfo(path, arcname='./' + arcname)
    ti.uid = ti.gid = 0
    ti.uname = ti.gname = 'root'
    if mode is not None:
        ti.mode = mode
    with open(path, 'rb') as fh:
        tf.addfile(ti, fh)

def build_control_tar_gz(out, control_dir):
    scripts = {'preinst', 'postinst', 'prerm', 'postrm'}
    with tarfile.open(out, 'w:gz', format=tarfile.USTAR_FORMAT) as tf:
        for name in ('control', 'conffiles', 'preinst', 'postinst', 'prerm', 'postrm'):
            p = os.path.join(control_dir, name)
            if os.path.exists(p):
                add_file(tf, p, name, mode=0o755 if name in scripts else 0o644)

def build_data_tar_gz(out, data_dir):
    with tarfile.open(out, 'w:gz', format=tarfile.USTAR_FORMAT) as tf:
        for root, dirs, files in os.walk(data_dir):
            dirs.sort(); files.sort()
            dirs[:] = [d for d in dirs if not skipped(d)]
            # opkg needs explicit directory entries (unlike apk mkpkg); without
            # them the parent dir is missing at extract time -> wfopen ENOENT.
            rel = os.path.relpath(root, data_dir)
            if rel != '.':
                ti = tarfile.TarInfo('./' + rel.replace(os.sep, '/') + '/')
                ti.type = tarfile.DIRTYPE
                ti.mode = 0o755
                ti.uid = ti.gid = 0
                ti.uname = ti.gname = 'root'
                ti.mtime = 0
                tf.addfile(ti)
            for f in files:
                if skipped(f):
                    continue
                full = os.path.join(root, f)
                arc = os.path.relpath(full, data_dir).replace(os.sep, '/')
                add_file(tf, full, arc)

def build_ipk(data_dir, control_dir, out_path):
    tmp = tempfile.mkdtemp()
    ctl = os.path.join(tmp, 'control.tar.gz')
    dat = os.path.join(tmp, 'data.tar.gz')
    db = os.path.join(tmp, 'debian-binary')
    build_control_tar_gz(ctl, control_dir)
    build_data_tar_gz(dat, data_dir)
    with open(db, 'w') as f:
        f.write('2.0\n')
    with tarfile.open(out_path, 'w:gz', format=tarfile.USTAR_FORMAT) as tf:
        add_file(tf, db, 'debian-binary', mode=0o644)
        add_file(tf, ctl, 'control.tar.gz', mode=0o644)
        add_file(tf, dat, 'data.tar.gz', mode=0o644)
    print(out_path)

if __name__ == '__main__':
    build_ipk(sys.argv[1], sys.argv[2], sys.argv[3])
