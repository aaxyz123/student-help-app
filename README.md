# Luminote

Luminote is a student productivity app with planning, notes, test generation, and a study chatbot.

## Run Locally

1. Install Flutter and run `flutter doctor`.
2. Install dependencies with `flutter pub get`.
3. Run the app with `flutter run`.

## Release Build Commands

- Android app bundle: `flutter build appbundle --release`
- Android APK: `flutter build apk --release`
- iOS: `flutter build ios --release`
- macOS: `flutter build macos --release`
- Windows: `flutter build windows --release`
- Linux: `flutter build linux --release`
- Web: `flutter build web --release`

## Android Signing Setup

1. Copy `android/key.properties.example` to `android/key.properties`.
2. Fill in your keystore values in `android/key.properties`.
3. Ensure your keystore file exists at the configured `storeFile` path.
4. Build with `flutter build appbundle --release`.

## Publish Readiness Checklist

- Unique bundle IDs are configured for Android/iOS/macOS/Linux.
- App version is set in `pubspec.yaml`.
- Store-safe app names and metadata are configured.
- Debug banner is disabled.
- Run `flutter analyze` and `flutter test` before publishing.

## Notes

- `android/key.properties` is ignored by git and should not be committed.
- Update icons and screenshots before store submission.
