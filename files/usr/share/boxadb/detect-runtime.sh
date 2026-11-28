#!/bin/sh
# 动态发现 mise 运行环境里的 node wrap 入口
# 输出：可执行的 wrap 脚本路径；找不到则 exit 1
# 实测（2026-11-28）：UCI 键 = mise.main.storage_root（config 名是 mise，非 mise-runtime）
#                    wrap 位于 <storage_root>/wrap/node-<版本>-<...>-<内容哈希>
# 纪律：绝不硬编码带内容哈希的实例路径（环境升级路径即变）

set -eu

RUNTIME_ROOT=$(uci -q get mise.main.storage_root 2>/dev/null || true)

# 兜底：扫描挂载盘上的约定路径
if [ -z "$RUNTIME_ROOT" ]; then
	for m in /mnt/*; do
		[ -d "$m/Configs/Runtime" ] || continue
		RUNTIME_ROOT="$m/Configs/Runtime"
		break
	done
fi

[ -n "$RUNTIME_ROOT" ] || exit 1

WRAP_DIR="$RUNTIME_ROOT/wrap"
[ -d "$WRAP_DIR" ] || exit 1

FOUND=""
# 优先 24.x（pair/ 钉死 v24），取字典序最新
for f in "$WRAP_DIR"/node-24*; do
	[ -f "$f" ] && [ -x "$f" ] && FOUND="$f"
done

# 兜底：任何 node 实例（版本不受控，桥侧自检兼容性）
if [ -z "$FOUND" ]; then
	for f in "$WRAP_DIR"/node-*; do
		[ -f "$f" ] && [ -x "$f" ] && FOUND="$f"
	done
fi

[ -n "$FOUND" ] || exit 1
printf '%s\n' "$FOUND"
