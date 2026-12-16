#!/usr/bin/env bash
# Set the release version in both crates, including the dependency on the library.
# Usage: set-version.sh X.Y.Z
set -euo pipefail
v="${1:?usage: set-version.sh X.Y.Z}"
[[ "$v" =~ ^[0-9]+\.[0-9]+\.[0-9]+([-+][0-9A-Za-z.-]+)?$ ]] || { echo "not a version: $v" >&2; exit 2; }
sed -i -E "0,/^version = \"[^\"]*\"/s//version = \"$v\"/" Cargo.toml just-mcp-lib/Cargo.toml
sed -i -E "s/^(just-mcp-lib = \{ version = )\"[^\"]*\"/\1\"$v\"/" Cargo.toml
