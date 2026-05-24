# Aloasta Web App Shell

Reusable Flutter mobile container for a responsive website using `flutter_inappwebview`, Firebase-ready push notifications, native download handling, and replaceable branding assets.

## Setup

1. Edit [lib/config/app_config.dart](/d:/code/2026_app/aloasta/lib/config/app_config.dart:1):
   - `appDisplayName`
   - `baseUri`
   - `apiBaseUri`
   - `allowedDomains`
   - support email
   - colors
   - feature flags
2. Replace the files inside `assets/branding/`:
   - `app_icon.png`
   - `splash_logo.png`
   - `notification_icon.png` as your optional design source
3. Run:
   ```bash
   flutter pub get
   dart run flutter_launcher_icons
   dart run flutter_native_splash:create
   flutter run
   ```

## Firebase Setup

Push is implemented but disabled by default until Firebase is configured.

1. Create Android and iOS apps in Firebase Console.
2. Run:
   ```bash
   dart pub global activate flutterfire_cli
   flutterfire configure
   ```
3. Confirm these files exist after setup:
   - `android/app/google-services.json`
   - `ios/Runner/GoogleService-Info.plist`
4. Enable the feature flags in [lib/config/app_config.dart](/d:/code/2026_app/aloasta/lib/config/app_config.dart:1):
   - `AppConfig.firebase.enabled = true`
   - `AppConfig.featureFlags.enablePushNotifications = true`

### Manual Apple Steps

- Enable `Push Notifications` in Xcode.
- Enable `Background Modes > Remote notifications` in Xcode.
- Upload an APNs key or certificate to Firebase Console.
- Run `pod install` from `ios/` on macOS.

## Laravel Push Notification Payload Example

```json
{
  "token": "DEVICE_FCM_TOKEN",
  "notification": {
    "title": "Order update",
    "body": "Your order is ready for pickup"
  },
  "data": {
    "title": "Order update",
    "body": "Your order is ready for pickup",
    "url": "https://example.com/orders/123",
    "type": "order",
    "image": "https://example.com/storage/notifications/order-123.png"
  },
  "android": {
    "priority": "high",
    "notification": {
      "channel_id": "web_shell_high_importance"
    }
  },
  "apns": {
    "payload": {
      "aps": {
        "sound": "default"
      }
    }
  }
}
```

Laravel notes:

- Keep Firebase server credentials only on the backend.
- Save the raw token from the Flutter app as-is.
- The WebView shell now listens for the `aloastaAuthBridge` handler and registers the mobile device against `POST /api/v1/devices/register` after web login.
- Send both `notification` and `data` for better cross-platform behavior.
- The app routes to `data.url` inside the WebView and falls back to the base URL.

## How To Reuse This App For Another Website

1. Update [lib/config/app_config.dart](/d:/code/2026_app/aloasta/lib/config/app_config.dart:1).
2. Replace the branding files in `assets/branding/`.
3. Regenerate splash and launcher assets.
4. Change Android/iOS package identifiers before store release if this is a new client app.
5. Re-run Firebase setup for the new bundle/package IDs if push is needed.

## Release Notes

- Android package ID: `com.aloasta.app`
- iOS bundle ID: `com.aloasta.app`
- Replace the debug signing config in `android/app/build.gradle.kts` with your release keystore before Play Store submission.
- Complete iOS signing, provisioning, and APNs/Firebase capability setup in Xcode on macOS.

## Commands

```bash
flutter pub get
dart pub global activate flutterfire_cli
flutterfire configure
flutter run
flutter build appbundle
flutter build ios
```
