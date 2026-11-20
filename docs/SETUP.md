# Setup Guide — Money Manager

Beginner-friendly notes for developing on Ubuntu with Flutter and Android.

## What you already have (verified)

- Ubuntu Linux
- Flutter 3.50.0
- Dart 3.14.0
- Android Studio + Android SDK at `~/Android/Sdk`
- Git + GitHub remote

## Useful commands

```bash
# Check tools
flutter doctor -v

# Get packages
flutter pub get

# Analyze and test
dart format .
flutter analyze
flutter test

# Run on Android emulator or phone
flutter devices
flutter emulators --launch Pixel_6
flutter run

# Build debug APK
flutter build apk --debug
```

## Android SDK path

Flutter detected the SDK at `/home/dulmina/Android/Sdk`. If a terminal does not see it, you can set:

```bash
export ANDROID_HOME=$HOME/Android/Sdk
export PATH=$PATH:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator
```

## Emulator disk space note

The `Medium_Phone_API_37.0` virtual phone needs about **12 GB free** under `~/.android/avd`. If startup fails with “Not enough space to create userdata partition”, free disk space or use a smaller AVD / a real phone.

## Git branches (simple explanation)

- **main** — stable, release-ready copy of the app.
- **dev** — everyday development; finished features land here first.
- **feature/...** — short temporary branches for one piece of work.

You do not need to create Pull Requests or Issues on GitHub for this project.

## Physical phone (later)

When we reach notification expense entry, connect your Android phone with USB debugging enabled so we can run the real-device test.
