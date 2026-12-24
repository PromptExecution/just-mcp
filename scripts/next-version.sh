#!/usr/bin/env bash
# Print the next release tag (for example v0.1.7), or nothing when no commit needs a release.
# `cog bump --dry-run` exits 0 in both cases, so the output has to be read.
set -euo pipefail
cog bump --auto --dry-run 2>/dev/null | grep -E '^v?[0-9]+\.[0-9]+\.[0-9]+' | tail -1 || true
