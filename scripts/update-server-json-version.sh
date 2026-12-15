#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"
REPO_ROOT="$(cd -- "${SCRIPT_DIR}/.." >/dev/null 2>&1 && pwd)"

cd "${REPO_ROOT}"

export JUST_MCP_REPO_ROOT="${REPO_ROOT}"

python - <<'PY'
import json
import pathlib
import re
import os

repo_root = os.environ.get("JUST_MCP_REPO_ROOT")
if not repo_root:
    raise SystemExit("JUST_MCP_REPO_ROOT is not set")
repo = pathlib.Path(repo_root)

override = os.environ.get("JUST_MCP_OVERRIDE_VERSION")
if override:
    version = override
else:
    cargo_path = repo / "Cargo.toml"
    cargo_text = cargo_path.read_text()
    match = re.search(r'^\s*version\s*=\s*"([^"]+)"', cargo_text, re.MULTILINE)
    if not match:
        raise SystemExit("Unable to determine version from Cargo.toml")
    version = match.group(1)

server_path = repo / "server.json"
server = json.loads(server_path.read_text())
identifier = f"ghcr.io/promptexecution/just-mcp:{version}"

server["version"] = version
for package in server.get("packages", []):
    registry_type = package.get("registryType")
    if registry_type == "oci":
        package["identifier"] = identifier
        package.setdefault("transport", {"type": "stdio"})
    elif registry_type in ("npm", "pypi"):
        # Per-package version pins npm/pypi entries to the release tag
        # (schema-optional, but required for deterministic installs).
        package["version"] = version
        package.setdefault("transport", {"type": "stdio"})

server_path.write_text(json.dumps(server, indent=2) + "\n")
print(f"Updated server.json to version {version}")  # output: log updated version

# Keep the npm and Python wrapper package versions in lockstep with the
# release tag: both wrappers download release assets for v${version}.
npm_path = repo / "npm" / "package.json"
npm_pkg = json.loads(npm_path.read_text())
npm_pkg["version"] = version
npm_path.write_text(json.dumps(npm_pkg, indent=2) + "\n")
print(f"Updated npm/package.json to version {version}")  # output: log updated version

pyproject_path = repo / "python" / "pyproject.toml"
pyproject_text = pyproject_path.read_text()
pyproject_new, count = re.subn(
    r'(?m)^version\s*=\s*"[^"]*"',
    f'version = "{version}"',
    pyproject_text,
    count=1,
)
if count != 1:
    raise SystemExit("Unable to update version in python/pyproject.toml")
pyproject_path.write_text(pyproject_new)
print(f"Updated python/pyproject.toml to version {version}")  # output: log updated version

init_path = repo / "python" / "just_mcp" / "__init__.py"
init_text = init_path.read_text()
init_new, count = re.subn(
    r'(?m)^__version__\s*=\s*"[^"]*"',
    f'__version__ = "{version}"',
    init_text,
    count=1,
)
if count != 1:
    raise SystemExit("Unable to update __version__ in python/just_mcp/__init__.py")
init_path.write_text(init_new)
print(f"Updated python/just_mcp/__init__.py to version {version}")  # output: log updated version
PY

git add server.json npm/package.json python/pyproject.toml python/just_mcp/__init__.py
