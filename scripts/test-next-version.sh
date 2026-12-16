#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd); t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
cd "$t"; git init -q -b main; git config user.name t; git config user.email t@example.invalid
printf 'tag_prefix = "v"\nbranch_whitelist = ["main"]\n' > cog.toml; git add cog.toml
git commit -qm "chore: start"; git tag v0.1.0
git commit -q --allow-empty -m "ci: nothing to release"
[ -z "$("$root/scripts/next-version.sh")" ] || { echo "expected no release"; exit 1; }
git commit -q --allow-empty -m "fix: something"
[ "$("$root/scripts/next-version.sh")" = v0.1.1 ] || { echo "expected v0.1.1"; exit 1; }
echo ok
