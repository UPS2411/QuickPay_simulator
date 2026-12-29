# QuickPay Android app

## Setup
1. Copy your pictures `1.jpeg` ... `40.jpeg` into `assets/` (names are case-sensitive).
2. Open a terminal in this folder:

       flutter upgrade
       flutter create . --platforms=android
       flutter pub get
       flutter run

`flutter create` adds the Android build files and keeps the files already here.

## APK
    flutter build apk --release
The file is `build/app/outputs/flutter-apk/app-release.apk` (signed with the debug key;
set up your own key before publishing to a store).

## Backend
Changing password/PIN and pictures in history need the updated `worker.js`:
replace it in your Terraform folder and run `terraform apply`.

## Android permissions
Already set in `android/app/src/main/AndroidManifest.xml`:

    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.CAMERA"/>

## Layout
- `lib/config.dart` API URL and picture path
- `lib/api.dart` server calls
- `lib/screens/` one file per screen
