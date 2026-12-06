# Releasing AppStack

AppStack is currently distributed as source only (see DISTRIBUTION.md). When prebuilt releases resume, they are GitHub releases with two assets: `AppStack-v<version>-arm64.zip` (made with `ditto`) and its `.sha256`. Binaries are never committed to the repository.

## Versions
- `MARKETING_VERSION` in the Xcode project (all targets) is the single source of truth, e.g. `0.1.1`. Increase `CURRENT_PROJECT_VERSION` (the build number) with every release.
- Release candidates use the same `MARKETING_VERSION` with an `-rc.N` suffix on the tag: `v0.1.1-rc.1`, `v0.1.1-rc.2`, then `v0.1.1`. Candidates are always prereleases.
- `CHANGELOG.md` must have a `## [x.y.z]` section; it becomes the release notes.

## Local release (signed with your Apple Development certificate)
```bash
scripts/release.sh 0.1.1-rc.1
```
This runs the unit tests and a clean, stripped arm64 Release build. It then packages the app and checks the extracted ZIP:
- checksum
- code signature
- arm64 only
- bundle version
- widget present
- no local `/Users/` paths left in the binaries
Finally it prints Gatekeeper's assessment and the signing certificate name, launches the extracted copy and quits it. Output goes to `dist/`.

Add `--publish` to create the GitHub release (needs `gh auth login`); add `--final` for a normal release instead of a prerelease (not allowed for `-rc.N`). The working tree must be clean and pushed.

> Privacy: an Apple Development signature embeds your certificate's name (for a personal Apple ID, your email address and name) in every copy of the app. Anyone who downloads the ZIP can read it with `codesign -dvv`. The script prints it so you can decide before publishing.

## No CI releases
Builds made by GitHub Actions are signed ad hoc, and ad hoc builds can't share data with the widget, so CI does not publish releases. CI only runs the tests and a Release build. Prebuilt releases wait for Developer ID signing (see DISTRIBUTION.md).

## Checklist
1. CI is green on `main`.
2. `MARKETING_VERSION`, build number and `CHANGELOG.md` updated and merged.
3. Release built and its checks passed.
4. On a Mac: install from the downloaded ZIP and run through `docs/ACCEPTANCE.md`; record results in `docs/STATUS.md`.
5. Promote: build the final version without `-rc` once a candidate passes.
