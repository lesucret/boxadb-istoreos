#!/bin/sh
# boxadb-istoreos ipk packaging for iStoreOS 24.10 (opkg).
# Same files/ frontend/bridge/pair as the apk build; only the packaging layer
# differs: opkg control + conffiles + postinst/prerm/postrm, meta json under
# usr/lib/opkg/meta, tar container via scripts/ipk-pack.py (USTAR, no PAX).
#
# Usage: FROM=<fnos-app-dir> DESKTOP=<main-repo-dir> ./build-ipk.sh
# Env:   PKG_VERSION / PKG_RELEASE
set -eu

PKG_NAME=boxadb
PKG_VERSION=${PKG_VERSION:-0.1.0}
PKG_RELEASE=${PKG_RELEASE:-2}
PKG_ARCH=${PKG_ARCH:-all}
FROM=${FROM:-}
DESKTOP=${DESKTOP:-}
ROOT=$(cd "$(dirname "$0")" && pwd)
STAGING="$ROOT/staging-ipk"
DATA="$STAGING/data"
CONTROL="$STAGING/control"
DESC="boxadb - Android TV/box wireless ADB assistant for iStoreOS"

# ---- 1. assemble data tree (identical to the apk build) ----
rm -rf "$STAGING"
mkdir -p "$DATA"

cp -R "$ROOT/files/"* "$DATA/"

mkdir -p "$DATA/www/luci-static/resources/view/boxadb"
cp -R "$ROOT/htdocs/luci-static/resources/view/boxadb/"* "$DATA/www/luci-static/resources/view/boxadb/"

# pair/ (protocol source of truth) comes from the fnOS repo; bridge.js is iStoreOS's own copy
if [ -n "$FROM" ]; then
	mkdir -p "$DATA/usr/share/boxadb"
	cp -R "$FROM/server/pair" "$DATA/usr/share/boxadb/"
fi

if [ -n "$DESKTOP" ]; then
	mkdir -p "$DATA/usr/share/boxadb/www"
	cp "$DESKTOP/index.html" "$DATA/usr/share/boxadb/www/"
	cp -R "$DESKTOP/css" "$DESKTOP/js" "$DATA/usr/share/boxadb/www/"
	[ -d "$DESKTOP/assets" ] && cp -R "$DESKTOP/assets" "$DATA/usr/share/boxadb/www/"
	sed -i.bak 's|https://github.com/wukongdaily/boxadb"|https://github.com/wukongdaily/boxadb-istoreos"|g' "$DATA/usr/share/boxadb/www/index.html" && rm -f "$DATA/usr/share/boxadb/www/index.html.bak"
fi

# TLS 证书由设备首启时 gen-tls.sh 按当前 LAN IP 动态生成（含 serverAuth），构建期不内置

# ---- 2. iStore app store metadata (opkg path: usr/lib/opkg/meta) ----
mkdir -p "$DATA/usr/lib/opkg/meta"
if [ -n "$DESKTOP" ] && [ -f "$DESKTOP/assets/AppIcon.png" ]; then
	mkdir -p "$DATA/www/luci-static/resources/app-icons"
	cp "$DESKTOP/assets/AppIcon.png" "$DATA/www/luci-static/resources/app-icons/$PKG_NAME.png"
fi
cat > "$DATA/usr/lib/opkg/meta/$PKG_NAME.json" <<EOF
{
  "name": "$PKG_NAME",
  "title": "盒子助手",
  "title_en": "boxadb",
  "entry": "/cgi-bin/luci/admin/services/boxadb",
  "author": "wukongdaily",
  "website": "https://github.com/wukongdaily/boxadb-istoreos",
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

chmod 755 "$DATA/etc/init.d/$PKG_NAME" "$DATA/usr/share/boxadb/detect-runtime.sh" "$DATA/usr/share/boxadb/gen-tls.sh" "$DATA/etc/hotplug.d/mount/99-$PKG_NAME" 2>/dev/null || true

# ---- 3. opkg control dir ----
mkdir -p "$CONTROL"
cat > "$CONTROL/control" <<EOF
Package: $PKG_NAME
Version: $PKG_VERSION-$PKG_RELEASE
Architecture: $PKG_ARCH
Maintainer: wukongdaily
Section: utils
Description: $DESC
EOF

echo "/etc/config/$PKG_NAME" > "$CONTROL/conffiles"

cat > "$CONTROL/postinst" <<EOF
#!/bin/sh
[ -n "\${IPKG_INSTROOT}" ] && exit 0
if [ -x /etc/init.d/$PKG_NAME ]; then
    /etc/init.d/$PKG_NAME enable
    /etc/init.d/$PKG_NAME start
fi
rm -f /tmp/luci-indexcache*
rm -rf /tmp/luci-modulecache*
killall -HUP rpcd 2>/dev/null
exit 0
EOF

cat > "$CONTROL/prerm" <<EOF
#!/bin/sh
[ -n "\${IPKG_INSTROOT}" ] && exit 0
if [ -x /etc/init.d/$PKG_NAME ]; then
    /etc/init.d/$PKG_NAME stop
    /etc/init.d/$PKG_NAME disable
fi
exit 0
EOF

cat > "$CONTROL/postrm" <<EOF
#!/bin/sh
rm -f /tmp/luci-indexcache*
rm -rf /tmp/luci-modulecache*
killall -HUP rpcd 2>/dev/null
exit 0
EOF

# ---- 4. pack ----
OUT="$ROOT/${PKG_NAME}_${PKG_VERSION}-${PKG_RELEASE}_${PKG_ARCH}.ipk"
rm -f "$OUT"
python3 "$ROOT/scripts/ipk-pack.py" "$DATA" "$CONTROL" "$OUT"
echo "[ok] $OUT"
