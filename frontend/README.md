# QuickPay app

## Run
Open a terminal in this folder:

    flutter create . --platforms=android,web
    flutter pub get
    flutter run -d chrome

`flutter create` adds the platform folders and keeps the files already here.

## Android release build
Add this line to `android/app/src/main/AndroidManifest.xml`, above `<application`:

    <uses-permission android:name="android.permission.INTERNET"/>

## Where things are
- `lib/api.dart`: API URL and every server call
- `lib/screens/`: one file per screen

## Next steps
- Camera QR scanning (for example the `mobile_scanner` package); for now, paste the QR text
- Profile picture picker (`profile_image` 1-40)
- Secure token storage (`flutter_secure_storage`)
