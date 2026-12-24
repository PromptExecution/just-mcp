#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd); t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
mkdir "$t/just-mcp-lib"; cp "$root/Cargo.toml" "$t/"; cp "$root/just-mcp-lib/Cargo.toml" "$t/just-mcp-lib/"
cd "$t"; "$root/scripts/set-version.sh" 9.8.7
[ "$(grep -c '^version = "9.8.7"' Cargo.toml)" = 1 ]
grep -q '^version = "9.8.7"' just-mcp-lib/Cargo.toml
grep -q '^just-mcp-lib = { version = "9.8.7"' Cargo.toml
[ "$(diff "$root/Cargo.toml" Cargo.toml | grep -c '^>')" = 2 ]
! "$root/scripts/set-version.sh" nonsense 2>/dev/null
echo ok
