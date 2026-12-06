# Distribution: signing, notarization and the widget's App Group

This explains how AppStack can be distributed to other Macs, what works today, and what a Developer ID release would need. Statements about other Macs are untested unless marked **verified**.

## Why signing matters for AppStack
The app and the widget share data (collection names and icon PNGs) through an **App Group container**. The group identifier is `$(TeamIdentifierPrefix)com.mechakoush.appstack`, i.e. `<TeamID>.com.mechakoush.appstack`, filled in at build time from the signing team and copied into each Info.plist as `AppStackAppGroup`. If macOS doesn't give both processes access to the same container, the widget shows nothing. The collections themselves live in `~/Library/Application Support/AppStack` and are not affected.

macOS accepts two forms of App Group identifier:
- **Team-prefixed** (`<TeamID>.something`): the form AppStack uses. On macOS it is authorized by the code signature's team, without a provisioning profile. (Since macOS 15, a group the signature does not authorize triggers a "would like to access data from other apps" prompt.)
- **`group.`-prefixed** (the iOS style): needs a provisioning profile that lists the group. AppStack does not use it.

## Signing options

| | Ad hoc (GitHub Actions) | Apple Development (free or paid account) | Developer ID + notarization (paid) |
|---|---|---|---|
| Cost | free | free | Apple Developer Program, US$99/year |
| Gatekeeper on another Mac | blocked; user must click Open Anyway | blocked; Open Anyway | opens normally |
| Team ID / App Group | none: the group becomes `com.mechakoush.appstack`, with no team to authorize it | builder's team | your team |
| Widget data | **does not work** (the app gets no group container; the widget lists no collections) | works on the builder's Mac (verified); other Macs unverified | expected to work (team-prefixed group, no profile needed); to verify |
| Personal data in the signature | none | certificate name: for a personal Apple ID this is your email address, and the certificate includes your name | "Developer ID Application: <legal name> (<TeamID>)" (public by design) |
| `get-task-allow` (debug) entitlement | no | **yes** (development builds are debuggable) | no (required for notarization) |

**Verified** (macOS 27.2.1): a source build with Apple Development signing works: the widget shows the collections and opens apps. A build signed ad hoc does not: the app's group container stayed empty and the widget listed no collections.

## Current policy
- **Build from source** is the only supported install method.
- No prebuilt downloads until AppStack is Developer ID signed and notarized. Ad hoc builds don't work, and Apple Development builds would embed the builder's certificate name (for a personal Apple ID: their email address and name).

## Developer ID + notarization (not yet set up)
Prerequisites:
- Apple Developer Program membership.
- A **Developer ID Application** certificate (Xcode › Settings › Accounts › Manage Certificates › + › Developer ID Application).
- An app-specific password for the Apple ID, stored once:
  ```bash
  xcrun notarytool store-credentials appstack-notary --apple-id <your Apple ID> --team-id <TEAMID>
  ```
  (It prompts for the app-specific password and stores it in your keychain. Never commit it.)

Build and notarize (manual, not yet in `scripts/release.sh`, untested):
```bash
xcodebuild -project AppStack.xcodeproj -scheme AppStack -configuration Release -archivePath build/AppStack.xcarchive archive DEVELOPMENT_TEAM=<TEAMID> DEPLOYMENT_POSTPROCESSING=YES STRIP_INSTALLED_PRODUCT=YES
```
```bash
xcodebuild -exportArchive -archivePath build/AppStack.xcarchive -exportPath build/export -exportOptionsPlist Config/ExportOptions-DeveloperID.plist
```
```bash
ditto -c -k --sequesterRsrc --keepParent build/export/AppStack.app build/AppStack-notarize.zip
```
```bash
xcrun notarytool submit build/AppStack-notarize.zip --keychain-profile appstack-notary --wait
```
```bash
xcrun stapler staple build/export/AppStack.app
```
```bash
spctl --assess --type execute --verbose=2 build/export/AppStack.app
```
The last command must print `accepted` and `source=Notarized Developer ID` on a Mac with Gatekeeper enabled. Then package the stapled app again with `ditto` for the release.

`Config/ExportOptions-DeveloperID.plist` does not exist yet; it needs `method` = `developer-id`, `signingStyle` = `automatic` and `teamID`. Requirements AppStack already meets:
- Hardened Runtime is on for both targets.
- No restricted entitlements: App Groups is team-prefixed, and the widget sandbox is standard.
- Release builds are stripped.

Things to check once:
- The App Group ID changes with the team, so if the paid team ID differs from the one used before, the widget's old container is abandoned. That is harmless: the app republishes everything on launch.
- After notarizing, install on a second Mac and confirm the widget shows icons and clicks open apps.

## Mac App Store
Out of scope. It would require sandboxing the app, which conflicts with opening arbitrary apps from any location.
