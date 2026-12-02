# Store readiness

Checklist for the first public release. Everything that can be prepared locally
lives in this folder or in the paths listed below; the items in **Console** must
be entered in App Store Connect and Google Play Console when the accounts are
ready.

## Accounts and identifiers

- [ ] Apple Developer Program membership (team `57A996DMHS`)
- [ ] Google Play Console account
- [ ] App Store Connect app record for `com.sshlink.sshlink`
- [ ] Play Console app for `com.sshlink.sshlink`
- [ ] Reserve the name **SSHLink** in both consoles before announcing it

## Versioning

- `pubspec.yaml` → `version: 1.0.0+1`
- Bump the build number (`+2`, `+3`, …) for every upload.
- Bump the semantic version for user-visible releases and update `CHANGELOG.md`.
- Play `versionCode` and iOS `CFBundleVersion` come from the build number.

## Android signing

The upload key is already configured locally:

- keystore: `android/app/sshlink-upload.jks`
- credentials: `android/key.properties`
- alias: `upload`
- both files are gitignored and **must never be committed**

**Back up the keystore and `key.properties` in two safe places.** Losing them
means you cannot update the app under the same identity unless Play App Signing
can reset the upload key.

On Play Console:

- [ ] Enrol in **Play App Signing** (Google manages the app signing key)
- [ ] Upload the AAB, not the APK
- [ ] Keep the upload certificate SHA-256 for reference:
      `63:B0:DB:EE:93:54:C0:AA:47:B2:66:24:E5:18:7B:FC:C1:5A:E6:3D:31:7C:43:D5:6B:AC:6F:06:0A:1E:4A:0D`

## iOS signing

- [ ] Distribution certificate and App Store provisioning profile for
      `com.sshlink.sshlink`
- [ ] Archive in Xcode (`Product → Archive`) and upload to App Store Connect
- [ ] The shared Runner scheme currently uses **Run = Release**; set it back to
      **Debug** only if you need hot reload

## Build commands

```bash
flutter pub get
flutter analyze
flutter test
flutter build appbundle --release
flutter build apk --release
flutter build ios --release
flutter build macos --release
```

Artifacts:

| Platform | Path |
| --- | --- |
| Play upload | `build/app/outputs/bundle/release/app-release.aab` |
| APK / sideload | `build/app/outputs/flutter-apk/app-release.apk` |
| iOS device | `build/ios/iphoneos/Runner.app` (archive for the App Store) |
| macOS | `build/macos/Build/Products/Release/SSHLink.app` |

## Store listing

Copy for both stores is in [`listing.md`](listing.md). Assets:

| Asset | Requirement | Local file |
| --- | --- | --- |
| App Store icon | 1024×1024 PNG, no alpha | `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png` |
| Play icon | 512×512 PNG | `img/play-store-icon-512.png` |
| Play feature graphic | 1024×500 PNG/JPEG | `img/play-feature-graphic.png` |
| iPhone 6.9" screenshots | 1320×2868, 3–10 | `store/screenshots/iphone-6.9/` |
| iPad 13" screenshots | 2064×2752, 3–10 | `store/screenshots/ipad-13/` |
| Play phone screenshots | 1080×1920, 2–8 | `store/screenshots/play-phone/` |
| Privacy policy | public URL | `privacy.html` |

## App Store Connect

- [ ] **App Privacy**: Data Not Collected (AI is optional and user-directed; review the third-party provider disclosure)
- [ ] **Age rating**: 4+ (developer tool, no objectionable content)
- [ ] **Export compliance**: SSHLink uses encryption for SSH. Answer the
      encryption question truthfully and file the required annual
      self-classification report if advised; do not mark it as exempt unless
      your legal review confirms it.
- [ ] **Local Network permission**: explain in the review notes that it is only
      used for LAN SSH hosts
- [ ] **Review notes**: no credentials needed; the demo sandbox is available
- [ ] **Support URL** and **Privacy Policy URL** set
- [ ] **Screenshots** for 6.9" iPhone and 13" iPad (the app is universal)
- [ ] **Encryption**: France declaration if distributing there

## Google Play Console

- [ ] **Data safety**: no data collected or shared by the developer, no tracking, no ads; AI prompts are optional and go only to the user's provider
- [ ] **Content rating** questionnaire
- [ ] **Target audience**: 13+ / developer tool, not designed for children
- [ ] **Ads**: no
- [ ] **App access**: all features available without login; demo sandbox
- [ ] **Privacy policy URL** set
- [ ] **Store listing** in Italian and English
- [ ] **Screenshots**, **feature graphic** and **512 icon**
- [ ] **Target API level**: 36 (already configured)
- [ ] **64-bit**: arm64 included by Flutter

## Security checks before publishing

- [ ] `android/key.properties`, `*.jks`, `.vault_key`, `vault.bin` are not
      committed (`git status` and `git check-ignore` confirm)
- [ ] No SSH credentials, tokens or personal hostnames in the repository
- [ ] No third-party trademarks or copied assets
- [ ] Encrypted vault and private-key export tested on a real device
- [ ] Known-host changed-key warning tested
- [ ] App works from a clean install with no stored data

## GitHub release

Release notes are in [`github-release.md`](github-release.md). Suggested steps:

```bash
git add .
git commit -m "SSHLink 1.0.0"
git tag v1.0.0
git push origin main --tags
gh release create v1.0.0 \
  build/app/outputs/flutter-apk/app-release.apk \
  build/app/outputs/bundle/release/app-release.aab \
  --title "SSHLink 1.0.0" \
  --notes-file store/github-release.md
```

Do not upload the AAB to GitHub if you prefer to keep only the APK public; both
are fine, but never attach the keystore or `key.properties`.
