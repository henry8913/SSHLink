#!/usr/bin/env bash
# Builds every distributable artifact for a local release and writes checksums.
# Run from the repository root: tool/build_release.sh
set -euo pipefail

VERSION=$(grep '^version:' pubspec.yaml | sed 's/version: *//; s/+.*//')
OUT="dist/v${VERSION}"
mkdir -p "$OUT"

echo "==> analyze"
flutter analyze

echo "==> test"
flutter test

echo "==> macOS"
flutter build macos --release
rm -rf "$OUT/SSHLink.app"
cp -R build/macos/Build/Products/Release/SSHLink.app "$OUT/SSHLink.app"

echo "==> iOS"
flutter build ios --release

echo "==> Android APK"
flutter build apk --release
cp build/app/outputs/flutter-apk/app-release.apk "$OUT/SSHLink-${VERSION}.apk"

echo "==> Android AAB"
flutter build appbundle --release
cp build/app/outputs/bundle/release/app-release.aab "$OUT/SSHLink-${VERSION}.aab"

echo "==> checksums"
(cd "$OUT" && shasum -a 256 SSHLink-*.apk SSHLink-*.aab > SHA256SUMS.txt)

echo
echo "Artifacts in $OUT"
ls -lh "$OUT"
