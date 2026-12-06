# Maintaining AppStack

A lightweight process for a one-person project. The goal: small, tested, honest releases.

## Bug triage (weekly, about 15 minutes)
1. New issues get `needs-triage` from the issue forms.
2. For each one:
   - **Reproduce it** on your Mac with the reported macOS version if you can.
   - If you can't reproduce it, ask for steps, versions or logs and label it `needs-repro`. Close it after 30 days without an answer.
   - If it's a confirmed bug, remove `needs-triage` and add `bug`, an area label (`widget`, `launching`, `app-window`, `persistence`) and a milestone.
3. **Severity order:** data loss or security first, then "a click doesn't open the app", then wrong widget display, then cosmetic issues.
4. Security reports arrive privately (Security › Advisories) and are never discussed in public issues; see [SECURITY.md](../SECURITY.md).

## Feature requests
- Check them against [PRODUCT.md](PRODUCT.md). Anything out of scope (text in the widget, themes, sync, networking, a menu bar icon, background processes) is closed with `wontfix` and a one-line pointer to PRODUCT.md.
- In-scope ideas get `enhancement`, and only get a milestone once you've decided to build them. Saying no keeps AppStack small; that's the product.

## Versions and releases
Semantic versioning; the process is in [RELEASING.md](RELEASING.md). Releases are source-only until Developer ID signing and notarization exist ([DISTRIBUTION.md](DISTRIBUTION.md)).

## Testing requirements
Before merging:
- CI is green: unit tests and an ad hoc Release build on macOS 26.
- Logic changes come with unit tests (Swift Testing, `AppStackTests/`). Every bug fix gets a regression test when the logic can be tested.

Before releasing:
- Build on a Mac with `scripts/build.sh --install --replace`.
- Re-run the manual checks in [ACCEPTANCE.md](ACCEPTANCE.md) that the release touches, and record PASS / FAIL / NOT RUN in [STATUS.md](STATUS.md).
- Run `scripts/measure.sh` when launching or the window changed.
- **Never mark something as passed that wasn't run.**

## Privacy safeguards
- Commits use the GitHub noreply address. Check it with `git config user.email` before committing.
- Never commit team IDs, certificates, `.p12` files, provisioning profiles, notarization credentials, `xcuserdata`, build output or ZIPs. `.gitignore` covers build output; `DEVELOPMENT_TEAM` stays empty in the project.
- Never publish a binary signed with an Apple Development certificate: it contains the builder's name and email.
- Screenshots: use apps you're happy to show, check for notifications and personal file names, and strip metadata ([SCREENSHOTS.md](SCREENSHOTS.md)).
- Keep AppStack free of networking, analytics and telemetry; reject contributions that add them.

## Community contributions
- Contributors follow [CONTRIBUTING.md](../CONTRIBUTING.md); the PR template asks exactly what was tested.
- Review for scope first, then correctness, then style. Small PRs get merged faster; ask to split large ones.
- Merge only with green CI. Prefer rebase-merge, which keeps each author's commits.
- Dependabot opens monthly PRs for the pinned GitHub Actions (label `dependencies`). Check the action's release notes, then merge when CI is green.
- Be kind and brief. Credit contributors in the changelog.
