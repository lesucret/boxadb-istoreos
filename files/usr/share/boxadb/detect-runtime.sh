#!/bin/sh
# Print an executable mise node wrap path, exit 1 if none found.
# Wrap instance names embed a content hash, so they must be resolved at every
# start, never hardcoded. Runtime root is stored in UCI key mise.main.storage_root.

set -eu

RUNTIME_ROOT=$(uci -q get mise.main.storage_root 2>/dev/null || true)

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
# prefer 24.x (pair/ targets Node 24), take the lexicographically newest
for f in "$WRAP_DIR"/node-24*; do
	[ -f "$f" ] && [ -x "$f" ] && FOUND="$f"
done

if [ -z "$FOUND" ]; then
	for f in "$WRAP_DIR"/node-*; do
		[ -f "$f" ] && [ -x "$f" ] && FOUND="$f"
	done
fi

[ -n "$FOUND" ] || exit 1
printf '%s\n' "$FOUND"
