#!/bin/sh
# 首启/重启时确保 TLS 证书含当前 LAN IP。
# 浏览器要求服务器证书带 extendedKeyUsage=serverAuth，且自签证书要匹配访问 host；
# 单网口 DHCP 设备的 IP 会变，所以每次启动按当前 IP 重签（IP 未变则跳过，避免例外失效）。
set -e

DIR=/etc/boxadb/tls
IP=$(uci -q get network.lan.ipaddr 2>/dev/null || true)
[ -n "$IP" ] || IP=127.0.0.1
mkdir -p "$DIR"

# 已有证书且 SAN 含当前 IP → 跳过
if [ -f "$DIR/cert.pem" ] && \
   openssl x509 -in "$DIR/cert.pem" -noout -text 2>/dev/null | grep -q "IP Address:$IP"; then
	exit 0
fi

openssl req -x509 -newkey rsa:2048 -nodes \
	-keyout "$DIR/key.pem" -out "$DIR/cert.pem" -days 3650 \
	-subj "/CN=boxadb" \
	-addext "subjectAltName=DNS:istoreos.lan,DNS:localhost,IP:127.0.0.1,IP:$IP" \
	-addext "basicConstraints=critical,CA:FALSE" \
	-addext "keyUsage=critical,digitalSignature,keyEncipherment" \
	-addext "extendedKeyUsage=serverAuth" 2>/dev/null
chmod 600 "$DIR/key.pem"
