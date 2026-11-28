#!/bin/sh
# boxadb-istoreos 打包脚本
# 免 SDK 出 OpenWrt 25.12 的 APKv3 包（apk mkpkg，与 buildroot package-pack.mk 同路径）
# 规范参考: miclaw build-apk.sh / OpenWrt include/package-pack.mk
#
# 用法:
#   ./build.sh                       # Docker 打包（macOS 本地，OrbStack 可用）
#   FROM=/path/to/boxadb ./build.sh  # 指定主仓路径（提供 pair/ 和前端 www/）
#   ./build.sh --assemble-only       # 只组装 staging/
#   APK_BIN=/path/to/apk ./build.sh  # 直接指定支持 mkpkg 的 apk 二进制
#
# 版本: PKG_VERSION / PKG_RELEASE 环境变量覆盖
set -eu

PKG_NAME=boxadb
PKG_VERSION=${PKG_VERSION:-0.1.0}
PKG_RELEASE=${PKG_RELEASE:-16}
PKG_ARCH=${PKG_ARCH:-noarch}          # 实测: apk v3 不认 "all"（opkg 时代叫法），必须 noarch
FROM=${FROM:-}
ROOT=$(cd "$(dirname "$0")" && pwd)
STAGING="$ROOT/staging"
DATA="$STAGING/data"
SCRIPTS="$STAGING/scripts"
DESC="boxadb - Android TV/box wireless ADB assistant for iStoreOS"

# ---- 1. 组装 data 树（= 设备上的安装路径） ----
rm -rf "$STAGING"
mkdir -p "$DATA"

cp -R "$ROOT/files/"* "$DATA/"

mkdir -p "$DATA/www/luci-static/resources/view/boxadb"
cp -R "$ROOT/htdocs/luci-static/resources/view/boxadb/"* "$DATA/www/luci-static/resources/view/boxadb/"

# 桥与 pair/：真源在 fnOS 版仓（纯 Node 桥），构建期拷入，不入 git
# fnOS 布局: <FROM>/server/{server.js,pair/}
if [ -n "$FROM" ]; then
	mkdir -p "$DATA/usr/share/boxadb"
	cp "$FROM/server/server.js" "$DATA/usr/share/boxadb/bridge.js"
	cp -R "$FROM/server/pair" "$DATA/usr/share/boxadb/"
fi

# 前端真源 = 主仓桌面源码（未打 fnOS 补丁：无「从NAS选择」钩子、SELF_HOSTED 运行时判定）
DESKTOP=${DESKTOP:-}
if [ -n "$DESKTOP" ]; then
	mkdir -p "$DATA/usr/share/boxadb/www"
	cp "$DESKTOP/index.html" "$DATA/usr/share/boxadb/www/"
	cp -R "$DESKTOP/css" "$DESKTOP/js" "$DATA/usr/share/boxadb/www/"
	[ -d "$DESKTOP/assets" ] && cp -R "$DESKTOP/assets" "$DATA/usr/share/boxadb/www/"
fi

# 自签证书在 Docker 步骤生成（容器内真 OpenSSL；LibreSSL 的 -addext 行为存疑）
TLS_DIR="$DATA/usr/share/boxadb/tls"
mkdir -p "$TLS_DIR"

# ---- 2. iStore 商店识别元数据（meta.mk JsonInfo 同格式，必须在 list 生成前放入 data）----
# 本地阶段随主包携带；正式上架 iStore 时再拆独立 app-meta-boxadb 壳包
mkdir -p "$DATA/lib/apk/meta"
# 商店卡片图标：meta.mk 约定路径 app-icons/<name>.png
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

# ---- 3. apk 包元数据（package-pack.mk 布局） ----
mkdir -p "$DATA/lib/apk/packages"
find "$DATA" \( -type f -o -type l \) -not -path "$DATA/lib/apk/packages/*" \
    | sed "s|^$DATA||" | sort > "$DATA/lib/apk/packages/$PKG_NAME.list"
echo "/etc/config/$PKG_NAME" > "$DATA/lib/apk/packages/$PKG_NAME.conffiles"
# conffiles_static 带 sha256（conffile 升级处理用）
CSUM=$(sha256sum "$DATA/etc/config/$PKG_NAME" 2>/dev/null | awk '{print $1}' \
    || shasum -a 256 "$DATA/etc/config/$PKG_NAME" | awk '{print $1}')
echo "/etc/config/$PKG_NAME $CSUM" > "$DATA/lib/apk/packages/$PKG_NAME.conffiles_static"

chmod 755 "$DATA/etc/init.d/$PKG_NAME" "$DATA/usr/share/boxadb/detect-runtime.sh" 2>/dev/null || true

# ---- 4. lifecycle 脚本（apk 命名，非 opkg postinst/prerm） ----
mkdir -p "$SCRIPTS"

# post-install / post-upgrade: 启用+拉起服务（无 node 时 init 自进“无配对模式”），刷新 LuCI
for s in post-install post-upgrade; do
cat > "$SCRIPTS/$s" <<EOF
#!/bin/sh
[ -n "\${IPKG_INSTROOT}" ] && exit 0
if [ -x /etc/init.d/$PKG_NAME ]; then
    /etc/init.d/$PKG_NAME enable 2>/dev/null
    /etc/init.d/$PKG_NAME start 2>/dev/null
fi
rm -f /tmp/luci-indexcache
rm -rf /tmp/luci-modulecache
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
rm -f /tmp/luci-indexcache
rm -rf /tmp/luci-modulecache
killall -HUP rpcd 2>/dev/null
exit 0
EOF
chmod 755 "$SCRIPTS"/*

if [ "${1:-}" = "--assemble-only" ]; then
    echo "[ok] staging assembled: $STAGING"
    exit 0
fi

# ---- 5. 打包（mkpkg 需 root → 容器；--xattrs=no 剥 macOS xattr 污染） ----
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
    # 实测：iStoreOS 设备 apk（apk-mbedtls 3.0.5）无 mkpkg 子命令 → 只能离线打包
    # 容器内 chown 成 root 属主（宿主挂载卷保留宿主 uid）
    docker run --rm -v "$ROOT:/work" -v "$STAGING:/staging" alpine:edge sh -ec "
        apk add --quiet apk-tools openssl
        chown -R 0:0 /staging/data /staging/scripts
        # 自签证书：SAN 覆盖 iStoreOS 常见默认地址；用户改 IP 后名字不符仍可「继续访问」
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
    echo "[err] 需要 docker（或 APK_BIN 指向支持 mkpkg 的 apk-tools v3）" >&2
    exit 1
fi

echo "[ok] $OUT"
