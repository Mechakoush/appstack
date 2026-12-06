# Releasing AppStack

AppStack is released **as source**: a GitHub release is a version tag plus notes, with no binaries attached. Binaries come only with Developer ID signing and notarization (see [DISTRIBUTION.md](DISTRIBUTION.md)).

## Versions
- Semantic versioning, `MAJOR.MINOR.PATCH`. While at 0.x: PATCH for fixes, MINOR for anything users would notice as new behavior. 1.0 is the first notarized download.
- `MARKETING_VERSION` in the Xcode project (all six build configurations) is the single source of truth. Increase `CURRENT_PROJECT_VERSION` (the build number) by one with every release.
- `CHANGELOG.md` has a `## [x.y.z] - YYYY-MM-DD` section for each release; it becomes the release notes.

## Source release (current process)
1. All changes for the release are merged and CI is green on `main`.
2. On a branch, set `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION`, rename `## [Unreleased]` in `CHANGELOG.md` to `## [x.y.z] - <date>`, and update the version in `README.md` and `docs/STATUS.md`. Open a pull request; merge it when CI is green.
3. On a Mac, from an up-to-date `main`: `scripts/build.sh --install --replace`, then run the manual checks in [ACCEPTANCE.md](ACCEPTANCE.md) that the release touches, and record results in [STATUS.md](STATUS.md).
4. Publish (creates the tag on the current `main`):
   ```bash
   gh release create vX.Y.Z --repo Mechakoush/appstack --target main --prerelease --title "AppStack vX.Y.Z" --notes-file <file with the changelog section>
   ```
   Use `--target main`, or a full 40-character commit hash; GitHub rejects short hashes. Drop `--prerelease` from 1.0 on.

## Binary release (after Developer ID is set up)
`scripts/release.sh` builds, verifies and packages a ZIP and its SHA-256 (`scripts/release.sh X.Y.Z-rc.1`; `--publish` uploads with `gh`). It currently signs with Apple Development, which embeds the builder's certificate name and isn't notarized, so **don't publish its output**. Before the first binary release, switch it to the Developer ID export and notarization steps in DISTRIBUTION.md and test it.

## No CI releases
CI builds are signed ad hoc, and ad hoc builds can't share data with the widget, so CI never publishes releases. It only runs the tests and a Release build.
