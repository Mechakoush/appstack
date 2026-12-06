# Distribution: signing, notarization and the widget's App Group

**Current policy: build from source.** No prebuilt binaries are published. This page explains why, and the workflow for Developer ID releases once an Apple Developer Program membership exists. Anything not marked **verified** is untested.

## Why signing matters
The app and the widget share data (collection names and icon PNGs) through an **App Group container**, `<TeamID>.com.mechakoush.appstack`. The group ID is filled in at build time from the signing team (`$(TeamIdentifierPrefix)`) and copied into each Info.plist as `AppStackAppGroup`. If macOS doesn't give both processes the same container, the widget shows nothing. The collections themselves (`~/Library/Application Support/AppStack`) are not affected.

A team-prefixed App Group is authorized by the code signature's team on macOS, without a provisioning profile. AppStack does not use the iOS-style `group.` prefix, which would need a profile.

## Signing options

| | Ad hoc | Apple Development (free Apple ID) | Developer ID + notarization (paid) |
|---|---|---|---|
| Cost | free | free | Apple Developer Program, US$99/year |
| Widget data | **does not work** (verified: no group container is granted, the widget lists no collections) | **works** (verified on macOS 27.2.1, source build) | expected to work; to verify |
| Gatekeeper on another Mac | blocked | blocked | opens normally |
| Personal data in the signature | none | certificate name (for a personal Apple ID: your email address and name) | "Developer ID Application: <legal name> (<TeamID>)", public by design |
| Suitable for | CI test builds | building for yourself | public downloads |

Building from source signs AppStack with **your own** Apple Development certificate. That's why the README asks every user to build it themselves, and why no development-signed build is ever published: it would contain the builder's certificate name.

## Developer ID release workflow (prepared, untested)

### One-time Apple setup (needs the paid membership)
1. Enroll in the Apple Developer Program as an individual at developer.apple.com (US$99/year; identity check can take a few days). Your legal name becomes part of every signature.
2. Xcode › Settings › Accounts › your team › **Manage Certificates › + › Developer ID Application**. The private key stays in your login keychain; export a password-protected `.p12` backup to an encrypted disk. Never commit it.
3. Create an **app-specific password** for your Apple ID at account.apple.com › Sign-In and Security.
4. Store notarization credentials in the keychain once (it asks for the app-specific password):
   ```bash
   xcrun notarytool store-credentials appstack-notary --apple-id <your Apple ID> --team-id <TEAMID>
   ```
5. Note the new team ID. If it differs from the one you build with today, the widget's App Group changes; that's harmless because AppStack republishes its data on launch.

### Each release
Keep the team ID out of the repository: pass it on the command line, and create the export options file under `build/` (ignored by git).
```bash
export TEAM=<TEAMID>
```
```bash
xcodebuild -project AppStack.xcodeproj -scheme AppStack -configuration Release -archivePath build/AppStack.xcarchive archive DEVELOPMENT_TEAM=$TEAM ARCHS=arm64 DEPLOYMENT_POSTPROCESSING=YES STRIP_INSTALLED_PRODUCT=YES
```
```bash
cat > build/ExportOptions.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>method</key><string>developer-id</string>
  <key>signingStyle</key><string>automatic</string>
  <key>teamID</key><string>$TEAM</string>
</dict></plist>
PLIST
```
```bash
xcodebuild -exportArchive -archivePath build/AppStack.xcarchive -exportPath build/export -exportOptionsPlist build/ExportOptions.plist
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
The last command must print `accepted` and `source=Notarized Developer ID`. Then package the stapled app for the release:
```bash
ditto -c -k --sequesterRsrc --keepParent build/export/AppStack.app dist/AppStack-v<version>-arm64.zip && shasum -a 256 dist/AppStack-v<version>-arm64.zip > dist/AppStack-v<version>-arm64.zip.sha256
```

### Before publishing the first binary
- Install the ZIP on a **second Mac** (or a fresh macOS user account): it opens without a Gatekeeper prompt, the widget lists collections, and clicks open apps. Record the result in STATUS.md.
- Check that `codesign -d --entitlements - build/export/AppStack.app` shows only the App Group, and that `get-task-allow` is absent.
- Update README › Install, SECURITY.md and this page.

Requirements AppStack already meets: Hardened Runtime on both targets, no restricted entitlements, stripped Release binaries, no network access.

## Mac App Store
Out of scope: it would require sandboxing the app, which conflicts with opening apps from any location the user chooses.
