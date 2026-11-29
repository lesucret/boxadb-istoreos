#!/bin/sh
# boxadb-istoreos packaging: SDK-free APKv3 via apk mkpkg (OpenWrt package-pack.mk layout)
#
# Usage:
#   ./build.sh                       # build via Docker (alpine:edge)
#   FROM=<fnos-app-dir> DESKTOP=<main-repo-dir> ./build.sh
#   ./build.sh --assemble-only       # only assemble staging/
#   APK_BIN=<apk-with-mkpkg> ./build.sh
#
# Env: PKG_VERSION / PKG_RELEASE / PKG_ARCH / FROM / DESKTOP
set -eu

PKG_NAME=boxadb
PKG_VERSION=${PKG_VERSION:-0.1.0}
PKG_RELEASE=${PKG_RELEASE:-18}
PKG_ARCH=${PKG_ARCH:-noarch}          # apk v3 rejects "all" (opkg-era name)
FROM=${FROM:-}
DESKTOP=${DESKTOP:-}
ROOT=$(cd "$(dirname "$0")" && pwd)
STAGING="$ROOT/staging"
DATA="$STAGING/data"
SCRIPTS="$STAGING/scripts"
DESC="boxadb - Android TV/box wireless ADB assistant for iStoreOS"

# ---- 1. assemble data tree (final install paths on device) ----
rm -rf "$STAGING"
mkdir -p "$DATA"

cp -R "$ROOT/files/"* "$DATA/"

mkdir -p "$DATA/www/luci-static/resources/view/boxadb"
cp -R "$ROOT/htdocs/luci-static/resources/view/boxadb/"* "$DATA/www/luci-static/resources/view/boxadb/"

# bridge + pair/ come from the fnOS repo (pure Node bridge), copied at build time
if [ -n "$FROM" ]; then
	mkdir -p "$DATA/usr/share/boxadb"
	cp "$FROM/server/server.js" "$DATA/usr/share/boxadb/bridge.js"
	cp -R "$FROM/server/pair" "$DATA/usr/share/boxadb/"
fi

# frontend comes from the desktop source (no fnOS-only build patches)
if [ -n "$DESKTOP" ]; then
	mkdir -p "$DATA/usr/share/boxadb/www"
	cp "$DESKTOP/index.html" "$DATA/usr/share/boxadb/www/"
	cp -R "$DESKTOP/css" "$DESKTOP/js" "$DATA/usr/share/boxadb/www/"
	[ -d "$DESKTOP/assets" ] && cp -R "$DESKTOP/assets" "$DATA/usr/share/boxadb/www/"
	# footer GitHub icon points to this repo, not the desktop main repo
	sed -i '' 's|https://github.com/wukongdaily/boxadb"|https://github.com/wukongdaily/boxadb-istoreos"|g' "$DATA/usr/share/boxadb/www/index.html"
fi

# ---- 2. iStore app store metadata (meta.mk JsonInfo layout) ----
mkdir -p "$DATA/lib/apk/meta"
if [ -n "$DESKTOP" ] && [ -f "$DESKTOP/assets/AppIcon.png" ]; then
	mkdir -p "$DATA/www/luci-static/resources/app-icons"
	cp "$DESKTOP/assets/AppIcon.png" "$DATA/www/luci-static/resources/app-icons/$PKG_NAME.png"
fi
cat > "$DATA/lib/apk/meta/$PKG_NAME.json" <<EOF
{
  "name": "$PKG_NAME",
  "title": "盒子助手",
  "title_en": "boxadb",
  "entry": "/cgi-bin/luci/admin/services/boxadb",
  "author": "wukongdaily",
  "website": "https://github.com/wukongdaily/boxadb",
  "version": "$PKG_VERSION",
  "release": $PKG_RELEASE,
  "arch": ["x86_64", "aarch64"],
  "description": "Android 盒子/电视的网页 ADB 助手：无线配对、安装应用、终端、遥控器。",
  "description_en": "Web ADB assistant for Android TV boxes: wireless pairing, install, terminal, remote.",
  "uci": "boxadb",
  "tags": ["tools"],
  "depends": ["boxadb"]
}
EOF

# ---- 3. apk package metadata ----
mkdir -p "$DATA/lib/apk/packages"
find "$DATA" \( -type f -o -type l \) -not -path "$DATA/lib/apk/packages/*" \
    | sed "s|^$DATA||" | sort > "$DATA/lib/apk/packages/$PKG_NAME.list"
echo "/etc/config/$PKG_NAME" > "$DATA/lib/apk/packages/$PKG_NAME.conffiles"
CSUM=$(sha256sum "$DATA/etc/config/$PKG_NAME" 2>/dev/null | awk '{print $1}' \
    || shasum -a 256 "$DATA/etc/config/$PKG_NAME" | awk '{print $1}')
echo "/etc/config/$PKG_NAME $CSUM" > "$DATA/lib/apk/packages/$PKG_NAME.conffiles_static"

chmod 755 "$DATA/etc/init.d/$PKG_NAME" "$DATA/usr/share/boxadb/detect-runtime.sh" 2>/dev/null || true

# ---- 4. lifecycle scripts (apk naming, not opkg postinst/prerm) ----
mkdir -p "$SCRIPTS"

for s in post-install post-upgrade; do
cat > "$SCRIPTS/$s" <<EOF
#!/bin/sh
[ -n "\${IPKG_INSTROOT}" ] && exit 0
if [ -x /etc/init.d/$PKG_NAME ]; then
    /etc/init.d/$PKG_NAME enable 2>/dev/null
    /etc/init.d/$PKG_NAME start 2>/dev/null
fi
rm -f /tmp/luci-indexcache*
rm -rf /tmp/luci-modulecache*
killall -HUP rpcd 2>/dev/null
exit 0
EOF
done

cat > "$SCRIPTS/pre-deinstall" <<EOF
#!/bin/sh
[ -n "\${IPKG_INSTROOT}" ] && exit 0
if [ -x /etc/init.d/$PKG_NAME ]; then
    /etc/init.d/$PKG_NAME stop 2>/dev/null
    /etc/init.d/$PKG_NAME disable 2>/dev/null
fi
exit 0
EOF

cat > "$SCRIPTS/post-deinstall" <<EOF
#!/bin/sh
rm -f /tmp/luci-indexcache*
rm -rf /tmp/luci-modulecache*
killall -HUP rpcd 2>/dev/null
exit 0
EOF
chmod 755 "$SCRIPTS"/*

if [ "${1:-}" = "--assemble-only" ]; then
    echo "[ok] staging assembled: $STAGING"
    exit 0
fi

# ---- 5. pack ----
OUT="$ROOT/$PKG_NAME-$PKG_VERSION-r$PKG_RELEASE.apk"

if [ -n "${APK_BIN:-}" ]; then
    "$APK_BIN" mkpkg \
        --xattrs=no \
        --info "name:$PKG_NAME" \
        --info "version:$PKG_VERSION-r$PKG_RELEASE" \
        --info "arch:$PKG_ARCH" \
        --info "description:$DESC" \
        --info "license:GPL-3.0" \
        --info "maintainer:wukongdaily" \
        --script "post-install:$SCRIPTS/post-install" \
        --script "post-upgrade:$SCRIPTS/post-upgrade" \
        --script "pre-deinstall:$SCRIPTS/pre-deinstall" \
        --script "post-deinstall:$SCRIPTS/post-deinstall" \
        --files "$DATA" --output "$OUT"
elif command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
    # mkpkg requires root and is not available in the on-device apk binary
    docker run --rm -v "$ROOT:/work" -v "$STAGING:/staging" alpine:edge sh -ec "
        apk add --quiet apk-tools openssl
        chown -R 0:0 /staging/data /staging/scripts
        mkdir -p /staging/data/usr/share/boxadb/tls
        openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes \\
            -keyout /staging/data/usr/share/boxadb/tls/key.pem \\
            -out /staging/data/usr/share/boxadb/tls/cert.pem -days 3650 \\
            -subj '/CN=boxadb.istoreos.lan' \\
            -addext 'subjectAltName=DNS:istoreos.lan,DNS:localhost,IP:127.0.0.1,IP:192.168.66.1,IP:192.168.1.1,IP:192.168.50.1' 2>/dev/null
        apk mkpkg \
            --xattrs=no \
            --info 'name:$PKG_NAME' \
            --info 'version:$PKG_VERSION-r$PKG_RELEASE' \
            --info 'arch:$PKG_ARCH' \
            --info 'description:$DESC' \
            --info 'license:GPL-3.0' \
            --info 'maintainer:wukongdaily' \
            --script 'post-install:/staging/scripts/post-install' \
            --script 'post-upgrade:/staging/scripts/post-upgrade' \
            --script 'pre-deinstall:/staging/scripts/pre-deinstall' \
            --script 'post-deinstall:/staging/scripts/post-deinstall' \
            --files /staging/data \
            --output /work/$(basename "$OUT")
    "
else
    echo "[err] needs docker or APK_BIN pointing to apk-tools v3 (mkpkg requires root)" >&2
    exit 1
fi

echo "[ok] $OUT"
