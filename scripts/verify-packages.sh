#!/usr/bin/env bash
# Release gate for issue #13 ("Package not available on npm").
#
# Proves that the published wrapper packages are installable from the public
# registries and that the documented command runs:
#   npm : npm install @promptexecution/just-mcp@<version> && npx --version
#   pypi: pip install just-mcp==<version> && just-mcp --version
#
# Both wrappers download the GitHub release assets for v<version>, so this job
# may fail while build-binaries.yml is still producing those assets; the retry
# loop below covers release-asset build lag and registry propagation.
#
# Usage: ./scripts/verify-packages.sh <version>   (version without leading v)
#
# Deterministic observations (REQ-012):
#   npm : "npm install ...@<version>" exit 0, postinstall produced an
#         executable just-mcp binary, and "<bin> --version" exit 0 with
#         non-empty stdout.
#   pypi: "pip install just-mcp==<version>" exit 0 and "just-mcp --version"
#         exit 0 with non-empty stdout.

set -euo pipefail

VERSION="${1:-}"
if [ -z "${VERSION}" ]; then
    echo "Usage: $0 <version>  (e.g. $0 0.2.0, no leading v)" >&2
    exit 2
fi

# Remove 'v' prefix if present
VERSION="${VERSION#v}"

# Retry budget: registry propagation + GitHub release-asset build lag.
MAX_ATTEMPTS="${VERIFY_PACKAGES_ATTEMPTS:-20}"
SLEEP_SECONDS="${VERIFY_PACKAGES_SLEEP:-30}"

PUBLIC_NPM_REGISTRY="https://registry.npmjs.org"

TMP_DIRS=()
cleanup() {
    local d
    for d in ${TMP_DIRS[@]+"${TMP_DIRS[@]}"}; do
        rm -rf "${d}"
    done
}
trap cleanup EXIT

last_error=""

run() {
    # Print every command before running it
    printf '+ %s\n' "$*"
    "$@"
}

# npm ecosystem: install the scoped package from the public registry and run
# the documented command. Returns 0 on success; sets last_error on failure.
verify_npm() {
    local dir="$1"
    local out binary

    if ! (cd "${dir}" && run npm install --registry "${PUBLIC_NPM_REGISTRY}" "@promptexecution/just-mcp@${VERSION}"); then
        last_error="npm install @promptexecution/just-mcp@${VERSION} failed"
        return 1
    fi

    # The postinstall hook downloads the GitHub release asset; the binary must exist.
    binary="${dir}/node_modules/@promptexecution/just-mcp/bin/just-mcp"
    if [ ! -x "${binary}" ] && [ ! -x "${binary}.exe" ]; then
        last_error="postinstall did not produce an executable binary at ${binary}"
        return 1
    fi

    printf '+ %s\n' "npx --no-install @promptexecution/just-mcp --version  (in ${dir})"
    if ! out="$(cd "${dir}" && npx --no-install @promptexecution/just-mcp --version 2>&1)"; then
        last_error="npx --no-install @promptexecution/just-mcp --version failed: ${out}"
        return 1
    fi
    if [ -z "${out}" ]; then
        last_error="npx --no-install @promptexecution/just-mcp --version produced empty output"
        return 1
    fi
    printf '   observed: %s\n' "${out}"
    return 0
}

# PyPI ecosystem: install into a fresh venv and run the console script.
verify_pypi() {
    local dir="$1"
    local out venv="${dir}/venv"

    if ! run python3 -m venv "${venv}"; then
        last_error="python3 -m venv ${venv} failed"
        return 1
    fi
    if ! run "${venv}/bin/pip" install "just-mcp==${VERSION}"; then
        last_error="pip install just-mcp==${VERSION} failed"
        return 1
    fi

    printf '+ %s\n' "${venv}/bin/just-mcp --version"
    if ! out="$("${venv}/bin/just-mcp" --version 2>&1)"; then
        last_error="just-mcp --version failed: ${out}"
        return 1
    fi
    if [ -z "${out}" ]; then
        last_error="just-mcp --version produced empty output"
        return 1
    fi
    printf '   observed: %s\n' "${out}"
    return 0
}

# retry_ecosystem <label> <verify_fn>
# Fresh mktemp -d per attempt; PASS with the proving command, FAIL on exhaustion.
retry_ecosystem() {
    local label="$1"
    local fn="$2"
    local attempt=1
    local dir

    while true; do
        dir="$(mktemp -d)"
        TMP_DIRS+=("${dir}")
        last_error=""
        if "${fn}" "${dir}"; then
            echo "PASS ${label}: ${label} package installs from the public registry at version ${VERSION} (fresh mktemp -d ${dir}; see command evidence above)"
            return 0
        fi
        if [ "${attempt}" -ge "${MAX_ATTEMPTS}" ]; then
            echo "FAIL ${label}: not installable after ${MAX_ATTEMPTS} attempts (each in a fresh mktemp -d, ${SLEEP_SECONDS}s apart). Last error: ${last_error}"
            return 1
        fi
        echo "   attempt ${attempt}/${MAX_ATTEMPTS} for ${label} failed (${last_error}); retrying in ${SLEEP_SECONDS}s..."
        attempt=$((attempt + 1))
        sleep "${SLEEP_SECONDS}"
    done
}

echo "Verifying packages for version ${VERSION} (retry budget: ${MAX_ATTEMPTS} attempts, ${SLEEP_SECONDS}s apart)"

failed=0
retry_ecosystem "npm (@promptexecution/just-mcp)" verify_npm || failed=1
retry_ecosystem "pypi (just-mcp)" verify_pypi || failed=1

if [ "${failed}" -ne 0 ]; then
    echo "FAIL verify-packages: one or more packages for version ${VERSION} are not installable from the public registries"
    exit 1
fi

echo "PASS verify-packages: npm and PyPI packages for version ${VERSION} installed and ran from the public registries"
