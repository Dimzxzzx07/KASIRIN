# Build & Release Guide

## Prerequisites
Flutter 3.24+ (Dart 3.5+). Platform toolchains: Android SDK (API 34, Java 17),
Xcode for iOS/macOS, Visual Studio C++ workload for Windows, GTK dev packages
for Linux (`ninja-build libgtk-3-dev`).

## One-time platform scaffolding
`android/` is committed. Other platforms are generated on demand:

```bash
flutter create --platforms=windows,linux .       # desktop
flutter create --platforms=ios,macos .           # Apple
bash scripts/patch_ios.sh                        # add camera/FaceID/Bluetooth plist keys
```

## Run / build locally

```bash
flutter pub get
flutter run                        # debug on attached device
flutter build apk --release        # Android APK
flutter build windows --release    # Windows
flutter build linux  --release     # Linux
flutter build macos  --release     # macOS
flutter build ios    --release --no-codesign   # unsigned iOS
```

Package an unsigned IPA:

```bash
mkdir Payload && cp -r build/ios/iphoneos/Runner.app Payload/
zip -r KASIRIN-ios-unsigned.ipa Payload
```

The IPA is unsigned: install via Xcode/AltStore/TestFlight after code signing
with your Apple Developer account. Android APK from CI is debug-signed so it
installs immediately for testing; add your own keystore for Play Store.

## Automated release artifacts

`.github/workflows/release.yml` runs on **every published GitHub Release**
(and manual dispatch) and attaches to the release:

| Artifact | Job / runner |
| --- | --- |
| `app-release.apk` (Android) | `android` / ubuntu |
| `KASIRIN-windows-x64.zip` | `windows` / windows-latest |
| `KASIRIN-linux-x64.tar.gz` | `linux` / ubuntu |
| `KASIRIN-macos.zip` + `KASIRIN-ios-unsigned.ipa` | `macos_ios` / macos-latest |

Publish a release (tag) and the binaries appear automatically:

```bash
gh release create v1.0.0 --title "KASIRIN v1.0.0" --notes "..."
```

## Version bump

Update `version: 1.0.0+1` in `pubspec.yaml` and `android/app/build.gradle`
(`versionCode`/`versionName`), then tag `vX.Y.Z`.
