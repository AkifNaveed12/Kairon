# Android release signing and build

## Identity (permanent — do not change)

| Item | Value |
|---|---|
| applicationId | `com.kairon.kairon` |
| Keystore | `%USERPROFILE%\.kairon\kairon-release.jks` (PKCS12, RSA 4096, valid 10000 days), **outside the repo** |
| Alias | `kairon` |
| Certificate | `CN=Kairon, O=Kairon` |
| Release SHA-1 | `BD:4D:7C:5A:8F:55:80:C9:F1:9D:0F:7D:15:D3:E7:46:C6:ED:99:0D` |
| Release SHA-256 | `3D:2F:6F:4A:97:5F:BE:4D:82:22:A3:AD:8E:34:D1:C8:61:81:61:7B:4C:08:C6:B8:04:D5:DA:F7:BE:CE:BE:8B` |

Fingerprints are public identifiers, not secrets. The keystore and its password are secrets.

**Back up now:** copy `kairon-release.jks` and the password from `mobile/android/key.properties` into the team's
password manager (two places). If the keystore is lost, installed copies of Kairon can never be updated; users would
have to uninstall and lose nothing server-side but must reinstall a new app.

## `mobile/android/key.properties` (gitignored, never commit)

```properties
storePassword=<from password manager>
keyPassword=<same>
keyAlias=kairon
storeFile=C:/Users/<you>/.kairon/kairon-release.jks
```

Without this file the release APK is built **unsigned** (it won't install). Gradle never falls back to the debug key.

## Google Sign-In

Native Google Sign-In on a release-signed APK needs an **Android OAuth client** in the team's Google Cloud project for
package `com.kairon.kairon` with the release SHA-1 above (the debug SHA-1 client stays for development). Only the
teammate who manages that project can add it. Until then, Google sign-in fails on the release APK; email sign-in works.

## Build

```bash
cd mobile
flutter clean && flutter pub get && flutter analyze && flutter test
flutter build apk --release --dart-define-from-file=env/prod.json   # APP_ENV=production, Render HTTPS API
sha256sum build/app/outputs/flutter-apk/app-release.apk
keytool -printcert -jarfile build/app/outputs/flutter-apk/app-release.apk   # must show CN=Kairon, O=Kairon
```

Bump `version:` in `pubspec.yaml` (name+build) for every release; the build number must always increase.

## Release candidates

| Version | SHA-256 of APK | Emulator | Physical device | Published |
|---|---|---|---|---|
| 0.2.0+3 | `f3dffc14e2effb7037acbbb6212a2cd7d9229e10f2cfb95ac30651cd47fbfd08` | installs, launches (API 36) | in progress | GitHub v0.2.0 (2026-12-08), asset checksum re-verified |
| 0.3.0+4 | `15c2b89794a33ca96a331a25be112ac9cbc9b54d497d8e512016458321f70ee0` | installs, launches, sign-in + Today + Timetable against Render (API 36) | pending | GitHub v0.3.0 (2026-12-11), release by Akif |
| 0.3.1+5 | `e6b9061ee9bda3986975a1ada6f6c06f41142e82320f0225595a540cc9564d4e` | not run (automated: 89 Flutter, 252 backend tests) | pending | GitHub v0.3.1 (2026-12-11) |
| 0.3.2+6 | `b417c502fd004e860b3c43d3ad1ea3ec097b1b867392a49f623adf1d375f8e83` | not run (emulator stayed offline; automated: 95 Flutter, 252 backend, timetable + calendar integration tests) | pending | GitHub v0.3.2 (2026-12-12) |
| 0.3.3+7 | `0c16def2b5fcdc30332c14631b31e83073584fbfc7aceb79562e013a08d116b2` | emulator (Pixel 8, production API): Timetable after a routine change, Week/Month, Plan totals match; automated: 96 Flutter tests | pending | GitHub v0.3.3 (2026-12-12) |

minSdk 24 (Android 7.0), targetSdk 36. Permissions: INTERNET, RECORD_AUDIO (voice input), notifications/boot
(reminders). Release network config is HTTPS-only.
