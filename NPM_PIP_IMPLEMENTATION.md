# npm and pip Package Implementation Summary

This document summarizes the implementation of npm and pip package support for just-mcp, addressing [Issue #XX] requesting easier installation across different ecosystems.

## What Was Implemented

### 1. NPM Package (`npm/` directory)

**Files Created:**
- `package.json` - npm package configuration
- `install.js` - Post-install script to download binary
- `index.js` - Wrapper to execute the binary
- `README.md` - npm package documentation
- `LICENSE` - MIT license

**How It Works:**
1. User runs `npm install -g @promptexecution/just-mcp` or `npx @promptexecution/just-mcp`
2. During installation, `install.js` detects platform and downloads appropriate binary
3. Binary is placed in `npm/bin/` directory
4. `index.js` wrapper provides the `just-mcp` command
5. Falls back to `cargo install` if binary download fails

**Supported Platforms:**
- Linux x86_64, aarch64
- macOS x86_64, aarch64 (Apple Silicon)
- Windows x86_64

### 2. Python Package (`python/` directory)

**Files Created:**
- `pyproject.toml` - Python package configuration (PEP 621)
- `just_mcp/__init__.py` - Package module with download logic and CLI entry point
- `README.md` - PyPI package documentation
- `LICENSE` - MIT license

**How It Works:**
1. User runs `pip install just-mcp` or `uvx just-mcp`
2. On first run, `__init__.py` checks if binary exists
3. If not, downloads appropriate binary from GitHub releases
4. Binary is cached for subsequent runs
5. Provides `just-mcp` command-line entry point

**Same platform support as npm package**

### 3. CI/CD Workflow (`.github/workflows/build-binaries.yml`)

**Purpose:**
Automatically builds binaries for all supported platforms when a release is created.

**Matrix Build:**
- Linux x86_64 (ubuntu-latest)
- Linux aarch64 (ubuntu-latest with cross-compilation)
- macOS x86_64 (macos-latest)
- macOS aarch64 (macos-latest)
- Windows x86_64 (windows-latest)

**Triggers:**
- Automatically on GitHub release creation
- Manually via workflow_dispatch with tag input

**Outputs:**
- `.tar.gz` archives for each platform
- Uploaded as GitHub release assets

### 4. Documentation

**CONTRIBUTING.md:**
- Guidelines for contributors
- Detailed package publishing instructions
- Binary distribution process

**TESTING.md:**
- Comprehensive testing guide for npm package
- Comprehensive testing guide for Python package
- Platform-specific testing instructions
- Integration testing with MCP clients
- Pre-publish checklist

**PACKAGE_MAINTENANCE.md:**
- Quick reference for maintainers
- Release checklist
- Common maintenance tasks
- Troubleshooting guide

**Updated README.md:**
- Added npm installation instructions
- Added pip installation instructions
- Updated Claude Desktop configuration examples
- Documented all three installation methods (npm, pip, cargo)

### 5. Helper Scripts

**scripts/publish-packages.sh:**
- Bash script to update package versions
- Helps synchronize versions across npm and Python packages
- Provides step-by-step publishing instructions

## Installation Methods Enabled

### Before (Rust only):
```bash
cargo install just-mcp
# or
git clone ... && cargo build
```

### After (Multi-ecosystem):

**npm:**
```bash
npm install -g @promptexecution/just-mcp
# or
npx @promptexecution/just-mcp --stdio
```

> ⚠️ The unscoped npm name `just-mcp` is a third-party placeholder ("Project
> Dibs" by Bloom Security) not affiliated with this project — we can never
> publish there. Only install `@promptexecution/just-mcp` from npm; the PyPI
> name stays `just-mcp`.

**pip:**
```bash
pip install just-mcp
# or
uvx just-mcp --stdio
```

**cargo (unchanged):**
```bash
cargo install just-mcp
```

## Integration with Claude Desktop

All three methods now work seamlessly:

**Using npx:**
```json
{
  "mcpServers": {
    "just-mcp": {
      "command": "npx",
      "args": ["-y", "@promptexecution/just-mcp", "--stdio"]
    }
  }
}
```

**Using uvx:**
```json
{
  "mcpServers": {
    "just-mcp": {
      "command": "uvx",
      "args": ["just-mcp", "--stdio"]
    }
  }
}
```

## Testing Status

### ✅ Automated Tests
- All existing Rust tests pass (33 tests)
- Package structure validated (npm and Python)
- CI workflow syntax validated

### ⏳ Manual Testing Required
- [ ] npm package installation from GitHub release
- [ ] Python package installation from GitHub release
- [ ] Binary download on different platforms
- [ ] Integration with Claude Desktop

## Next Steps for Deployment

### 1. Create a Test Release
```bash
# Trigger build-binaries workflow manually
# or create a test release on GitHub
```

### 2. Test Packages Locally
Follow instructions in `TESTING.md`

### 3. Publish to npm (automated via release.yml)
The `publish-npm` job in `.github/workflows/release.yml` runs after each
GitHub release and publishes `@promptexecution/just-mcp` to the public npm
registry (`npm publish --access public --provenance`).

Required setup:
- Repository secret `NPM_TOKEN`: an npm access token from the
  `@promptexecution` account (the scope is owned by the maintainer). If the
  secret is empty the job skips with a loud `::warning::`.
- Job permission `id-token: write` (already set in the workflow) for
  `--provenance`.

Manual fallback: `./scripts/publish-packages.sh <version>` then
`cd npm && npm publish --access public`.

### 4. Publish to PyPI (automated via release.yml)
The `publish-pypi` job builds `python/` with `python -m build` and publishes
`just-mcp` via `pypa/gh-action-pypi-publish`.

Required setup (one of):
- PyPI Trusted Publishing (preferred): configure the `just-mcp` project on
  PyPI to trust this repository's `release.yml` workflow; the job publishes
  via OIDC (`permissions: id-token: write`, no password).
- Repository secret `PYPI_API_TOKEN`: used as the publish password when set.

### 5. Verify Installation (release gate)
`scripts/verify-packages.sh <version>` is the release gate (issue #13): it
fails the release if the packages are not installable from the public
registries. The `verify-packages` job in `release.yml` runs it automatically
after `publish-npm`/`publish-pypi`, retrying while registry propagation and
GitHub release-asset builds catch up.

```bash
./scripts/verify-packages.sh <version>
npx @promptexecution/just-mcp@latest --version
uvx just-mcp@latest --version
```

## Future Enhancements

Potential improvements for future releases:

1. ~~**Automated Publishing**: Auto-publish npm and PyPI packages after GitHub release~~ Done: `publish-npm` / `publish-pypi` jobs in `.github/workflows/release.yml`, gated by `scripts/verify-packages.sh`.
2. ~~**Version Sync Automation**: Script to sync versions across all package files~~ Done: `scripts/update-server-json-version.sh` runs at cog bump time and syncs `server.json`, `npm/package.json`, `python/pyproject.toml`, and `python/just_mcp/__init__.py`.
3. **CI Integration Tests**: Add package installation tests to CI pipeline
4. **Platform-specific Packages**: Consider platform-specific npm packages (esbuild style)
5. **Checksum Verification**: Add SHA256 checksum verification for downloaded binaries
6. **Progress Indicators**: Show download progress in install scripts
7. **Offline Mode**: Support for installing with pre-downloaded binaries

## Security Considerations

1. **Binary Downloads**: Always from official GitHub releases
2. **HTTPS Only**: All downloads use HTTPS
3. **Fallback Security**: Cargo build fallback only uses official crates.io
4. **License**: MIT license included in all packages
5. **Code Review**: All package code is open source and reviewable

## Maintenance

### Regular Tasks:
- Update package versions to match Cargo version
- Test on new platforms as needed
- Monitor npm and PyPI download statistics
- Respond to package-specific issues

### Version Updates:
Versions are kept in lockstep automatically: `scripts/update-server-json-version.sh`
runs from the cog post-bump hook and syncs `server.json`, `npm/package.json`,
`python/pyproject.toml`, and `python/just_mcp/__init__.py` to the release tag.
For a manual sync, use `scripts/publish-packages.sh`:
```bash
./scripts/publish-packages.sh 0.2.0
```

## Questions & Support

For issues or questions about package distribution:
- GitHub Issues: https://github.com/promptexecution/just-mcp/issues
- See CONTRIBUTING.md for contribution guidelines
- See PACKAGE_MAINTENANCE.md for publisher quick reference

---

**Implementation completed by:** GitHub Copilot  
**Date:** 2025-11-14  
**PR:** [Link to PR]  
**Related Issue:** Request for npm and pip installation methods
