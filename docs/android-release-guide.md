# Android Release Signing & Packaging Guide

This guide explains how to generate a release signing keystore, configure credentials safely, and build production release APKs/AABs for Money Manager.

---

## 1. Keystore Security Rules

> [!CAUTION]
> **Never commit your `.keystore`, `.jks`, or `key.properties` file to Git!**
> Anyone who obtains your keystore and password can update or impersonate your application. Keep secure local and offline backups of your keystore.

The repository is pre-configured with `.gitignore` to ignore:
- `android/key.properties`
- `**/*.keystore`
- `**/*.jks`

---

## 2. Generating a Release Keystore

Run the following command in your terminal (using Java `keytool` included with the Android SDK or JDK):

```bash
keytool -genkey -v -keystore ~/money-manager-upload-key.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

You will be prompted to:
1. Enter a strong keystore password (e.g. `MyStrongPassword123!`).
2. Enter your name and organizational unit.
3. Confirm details with `yes`.

---

## 3. Configuring `key.properties`

1. Inside the `android/` directory of the project, make a copy of `key.properties.example` named `key.properties`:

   ```bash
   cp android/key.properties.example android/key.properties
   ```

2. Open `android/key.properties` and replace the placeholder text with your actual keystore details:

   ```properties
   storePassword=YourKeystorePasswordHere
   keyPassword=YourKeyPasswordHere
   keyAlias=upload
   storeFile=/home/your-user/money-manager-upload-key.jks
   ```

> [!IMPORTANT]
> Release builds (`assembleRelease`, `bundleRelease`) require a valid `android/key.properties` and keystore file. If `key.properties` is missing, contains placeholder values, or points to a non-existent keystore, the Release build will fail explicitly rather than falling back to the debug signing key. Debug builds continue to use the standard Android debug key.

---

## 4. Building the Release Binary

### Release APK
To compile a production release APK for manual distribution or testing:

```bash
flutter build apk --release
```

The output file is generated at:
`build/app/outputs/flutter-apk/app-release.apk`

### Android App Bundle (for Google Play Store)
To compile an AAB:

```bash
flutter build appbundle --release
```

The output file is generated at:
`build/app/outputs/bundle/release/app-release.aab`

---

## 5. Verifying the Built APK

You can verify the package information, permissions, and signing of the generated APK:

```bash
# Check APK details with AAPT / build-tools:
aapt dump badging build/app/outputs/flutter-apk/app-release.apk | grep -E "package|launchable-activity|uses-permission"

# Install onto a connected Android device:
flutter install --release
```

