# Release pipeline

## How releases are produced
`.github/workflows/release.yml` runs on every pushed `v*` tag (and on manual `workflow_dispatch`):

| Job | Runner | Output |
| --- | --- | --- |
| `android` | ubuntu-latest (JDK 17) | `KASIRIN-android.apk` (universal, release-signed with the debug key) |
| `windows` | windows-latest | `Kasirin-windows.zip` (x64 bundle) |
| `linux` | ubuntu-latest (GTK3 dev + ninja installed) | `Kasirin-linux.tar.gz` |
| `apple` | macos-latest | `Kasirin-macos.zip` + `Kasirin-ios-unsigned.zip` |
| `release` | ubuntu-latest | Attaches all five files to the GitHub Release for the tag (body from `RELEASE_NOTES.md`) |

Flutter is pinned to **3.24.5 stable** for reproducible builds; `flutter_launcher_icons` regenerates the platform icons from `assets/icon/app_icon.png` before each build.

## Cutting a release

```bash
# after committing your changes
git tag v1.0.1
git push origin v1.0.1
```

The workflow builds every target (~25-35 minutes) and attaches the binaries to the release automatically. Progress is visible under the repository's **Actions** tab.

## iOS notes
The CI iOS build is **unsigned** (`flutter build ios --release --no-codesign`) because the pipeline has no Apple developer certificate. To distribute on devices:

1. Download `Kasirin-ios-unsigned.zip` from the release.
2. Either sideload it with AltStore / Sideloadly (free Apple ID), or
3. Open `ios/Runner.xcworkspace` in Xcode on macOS, set your signing team, and run `flutter build ipa`.

## Android signing
The release APK is signed with the debug keystore by default (works for sideloading). For Play Store distribution create your own keystore and add `android/key.properties` + signing config (never commit the keystore).

## Local builds

```bash
flutter build apk --release      # Android
flutter build windows --release  # Windows
flutter build linux --release    # Linux
flutter build macos --release    # macOS
flutter build ios --release --no-codesign  # iOS (macOS only)
```

## Versioning
Bump `version:` in `pubspec.yaml` (`1.0.0+1` = versionName+versionCode) before tagging so Android/iOS build numbers advance.
