# Khelkadam

Khelkadam's original code and materials are proprietary. See [LICENSE](LICENSE)
for the terms. Third-party dependencies, fonts, and reference materials retain
their own licenses and rights.

An offline Flutter quiz for ages 3–9. Each age group has 500 levels, with one question per attempt. Profiles, progress, settings, and play reports stay on the device.

## Development checks

Run `flutter pub get`, then `flutter analyze` and `flutter test`. To check the question bank, run `dart tool/verify_question_bank.dart`. Add `--require-translations` to check release coverage for Hindi and Marathi, including whether a question still uses its English prompt.

See [implementation plan](IMPLEMENTATION_PLAN.md) for offline content, invite URL configuration, and device verification. Translated question files are generated ahead of time and bundled with the app.

## Android release signing

For distribution, create a local `android/key.properties` with `storeFile`, `storePassword`, `keyAlias`, and `keyPassword` for the upload or distribution key. Use a path relative to `android/` or an absolute path written with forward slashes. The properties file and keystore are ignored by Git. Without the properties file, release output is unsigned. Use a debug build for local sideloading without a production key.

To test release-mode behavior on Android without a production key, opt in to local test signing for the build. In PowerShell:

```powershell
$env:ORG_GRADLE_PROJECT_khelkadamLocalTestSigning = 'true'
try { flutter build apk --release } finally { Remove-Item Env:ORG_GRADLE_PROJECT_khelkadamLocalTestSigning }
```

This uses the Android debug key when no production configuration is present. A production key takes precedence. Keep debug-signed APKs for local testing.

Before sideloading, use `apksigner verify --verbose <apk>` to check the signature and `python tool/verify_apk_assets.py <apk>` to compare bundled question banks, media, and fonts with the workspace. The asset check does not verify which Dart source revision was compiled.
