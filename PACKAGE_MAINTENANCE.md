# Package Maintenance Quick Reference

Quick reference for maintaining npm and pip packages for just-mcp.

## Release Checklist

### 1. Create GitHub Release (Automated via CI/CD)

When changes are pushed to `main` branch with conventional commits:
- CI runs tests
- Release workflow creates GitHub release with version bump
- Binary build workflow creates multi-platform binaries
- Binaries are uploaded to GitHub release

### 2. Update Package Versions

Versions are synced automatically at bump time: the cog post-bump hook runs
`scripts/update-server-json-version.sh`, which sets `server.json`,
`npm/package.json`, `python/pyproject.toml`, and `python/just_mcp/__init__.py`
to the release version (all four must match the release tag — the npm and
Python wrappers download `v<version>` GitHub release assets).

For a manual sync (e.g. outside a release):

```bash
# Use the helper script
./scripts/publish-packages.sh 0.1.0

# Or run the same sync the release flow uses
JUST_MCP_OVERRIDE_VERSION=0.1.0 ./scripts/update-server-json-version.sh
```

### 3. Test Packages Locally

See [TESTING.md](TESTING.md) for comprehensive testing instructions.

Quick tests:
```bash
# npm
cd npm && npm pack && npm install -g promptexecution-just-mcp-0.1.0.tgz

# Python
cd python && python -m build && pip install dist/just_mcp-0.1.0-py3-none-any.whl
```

### 4. Publish to npm (automated via release.yml)

The `publish-npm` job in `.github/workflows/release.yml` runs after each
GitHub release and publishes **`@promptexecution/just-mcp`** to the public npm
registry with `npm publish --access public --provenance`.

Required setup:
- Repository secret `NPM_TOKEN` (npm access token for the `@promptexecution`
  account). If unset, the job skips with a loud `::warning::`.
- Job permission `id-token: write` (set in the workflow) for provenance.

Manual fallback (first-time setup: `npm login` as `@promptexecution`):

```bash
cd npm
npm publish --access public
npm info @promptexecution/just-mcp
```

### 5. Publish to PyPI (automated via release.yml)

The `publish-pypi` job in `.github/workflows/release.yml` builds `python/`
with `python -m build` and publishes `just-mcp` via
`pypa/gh-action-pypi-publish`.

Required setup (one of):
- PyPI Trusted Publishing (preferred): configure the `just-mcp` project on
  PyPI to trust this repository's `release.yml` workflow. The job then
  publishes via OIDC (`permissions: id-token: write`, no password).
- Repository secret `PYPI_API_TOKEN`: used as the publish password when set.

Manual fallback:

```bash
cd python
pip install twine
python -m build
python -m twine upload dist/*

# Verify
pip index versions just-mcp
```

### 6. Verify Installation (release gate)

`scripts/verify-packages.sh <version>` is the release gate from issue #13:
it installs `@promptexecution/just-mcp@<version>` from npm and
`just-mcp==<version>` from PyPI into fresh temp dirs and runs the documented
`--version` command. It **fails the release** when the packages are not
installable from the public registries. The `verify-packages` job in
`release.yml` runs it after `publish-npm`/`publish-pypi` (gated on
`has_changes`), retrying while registry propagation and GitHub release-asset
builds catch up.

```bash
./scripts/verify-packages.sh 0.1.0
npx @promptexecution/just-mcp@latest --version
uvx just-mcp@latest --version
```

### 7. Update Documentation

- Update main README.md with new version numbers if needed
- Add to CHANGELOG.md if not auto-generated
- Update any version-specific documentation

## Common Tasks

### Update Binary Download URL

If GitHub release structure changes, update:
- `npm/install.js` - `downloadUrl` construction
- `python/just_mcp/__init__.py` - `download_binary()` function

### Add New Platform Support

1. Add to `PLATFORM_MAP` in:
   - `npm/install.js`
   - `python/just_mcp/__init__.py`

2. Add to `.github/workflows/build-binaries.yml` matrix

3. Test on new platform

### Debug Installation Issues

Enable verbose logging:

```bash
# npm
npm install --loglevel verbose @promptexecution/just-mcp

# Python  
pip install --verbose just-mcp
```

Check package contents:
```bash
# npm
cd npm && npm pack
tar -tzf promptexecution-just-mcp-0.1.0.tgz

# Python
unzip -l dist/just_mcp-0.1.0-py3-none-any.whl
```

## Version Synchronization

Keep versions synchronized across:
- `Cargo.toml` (main crate)
- `just-mcp-lib/Cargo.toml` (library crate)
- `server.json` (top-level + per-package npm/pypi entries)
- `npm/package.json` (must equal the release tag: the wrapper downloads `v<version>` release assets)
- `python/pyproject.toml`
- `python/just_mcp/__init__.py`

`scripts/update-server-json-version.sh` (run from the cog post-bump hook and
by the `publish-npm`/`publish-pypi` jobs) keeps the wrapper files in lockstep.
Use the `publish-packages.sh` script for a manual npm/Python version update.

## Publishing Permissions

### npm
- The npm package is **`@promptexecution/just-mcp`**, published from the
  maintainer's `@promptexecution` npm account (scope owner).
- The unscoped name `just-mcp` is TAKEN by a third-party security placeholder
  ("Project Dibs" by Bloom Security, npm user `golan125`). It is **not
  affiliated with this project** and we can never publish there — do not
  attempt it.

### PyPI
- Requires PyPI account with publish permissions for `just-mcp` package
- First publish: Package name must be available
- Can use TestPyPI for testing: `python -m twine upload --repository testpypi dist/*`

## Rollback Procedure

### npm
```bash
# Deprecate specific version
npm deprecate @promptexecution/just-mcp@0.1.0 "Bug in binary download"

# Publish fix as patch version
npm version patch
npm publish
```

### PyPI
PyPI does not allow deleting published versions. Options:
1. Publish a new fixed version (recommended)
2. Yank the release (makes it unavailable for new installs but keeps it for existing)

## Support Channels

For issues with package distribution:
- GitHub Issues: https://github.com/promptexecution/just-mcp/issues
- Check npm package page: https://www.npmjs.com/package/@promptexecution/just-mcp
- Check PyPI package page: https://pypi.org/project/just-mcp/

## Automation Opportunities

~~Consider automating in the future:~~ The following are now automated in
`.github/workflows/release.yml`:
- Auto-publish to npm after GitHub release (`publish-npm` job)
- Auto-publish to PyPI after GitHub release (`publish-pypi` job)
- Auto-sync version numbers across all package files
  (`scripts/update-server-json-version.sh`)
- Release gate that proves the packages install from the public registries
  (`scripts/verify-packages.sh`, `verify-packages` job)

Still open:
- Automated integration testing in CI/CD
