# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Purpose

Reusable Flutter mobile container ("web-app shell") that wraps a responsive website in `flutter_inappwebview` with Firebase push, native downloads, and replaceable branding. The same codebase is intended to be re-skinned per client by editing `lib/config/app_config.dart` and swapping the files in `assets/branding/`.

## Commands

```bash
flutter pub get
flutter analyze                              # lint (flutter_lints via analysis_options.yaml)
flutter test                                 # run all tests
flutter test test/app_config_test.dart       # run a single test file
flutter test --name "base URL host"          # filter by test name
flutter run                                  # debug on attached device
flutter build appbundle                      # Android release
flutter build ios                            # iOS release (macOS only)

# Regenerate launcher icon + splash from assets/branding/ after swapping art
dart run flutter_launcher_icons
dart run flutter_native_splash:create

# Firebase / FCM setup (only when enabling push)
dart pub global activate flutterfire_cli
flutterfire configure
```

## Architecture

Entry flow: `main.dart` → `app/bootstrap.dart` (the real composition root) → `AppRoot` (`app/app.dart`) → `WebViewShellPage`.

`bootstrap()` is where **all long-lived services are constructed once and wired by constructor injection** into `AppRoot`. There is no DI container — if a new service is added, it must be instantiated in `bootstrap()` and threaded through `AppRoot` → `WebViewShellPage`. `DownloadService.initializePlugin()` must run before `DownloadService.create()` because `flutter_downloader` requires a static init before any instance is created.

### Central config: `lib/config/app_config.dart`
Single source of truth for branding, URLs, allowed domains, feature flags, and Firebase toggles. **Everything user-visible or environment-specific routes through `AppConfig`** — never hardcode a URL, color, or feature toggle elsewhere. Key toggles:
- `AppConfig.firebase.enabled` + `AppConfig.featureFlags.enablePushNotifications` must **both** be true for FCM code paths to activate. Push-related services (`NotificationService`, `MobileDeviceRegistrationService`) no-op when either is false, so the app builds and runs without `google-services.json` / `GoogleService-Info.plist` present.
- `AppConfig.allowedDomains` gates in-app navigation via `isAllowedUri()`. URLs outside the allowlist are opened in the external browser via `url_launcher` instead of the WebView.

### WebView shell: `lib/features/webview/presentation/webview_shell_page.dart`
The single screen of the app. Responsibilities that live here rather than being split:
- **Navigation policy** — `_handleUriNavigation` funnels every URL through `UrlUtils.isSpecialScheme` / `UrlUtils.isBrowserCompatible` / `AppConfig.isAllowedUri`. Special schemes (`tel:`, `mailto:`, `whatsapp:`, `intent:`, etc.) and out-of-allowlist http(s) are launched externally; everything else stays in the WebView.
- **JS↔Native bridge** — registers a JavaScript handler named by `AppConfig.authBridgeHandlerName` (`aloastaAuthBridge`). The website posts `{type: 'login'|'register'|'sync'|'logout', token: ...}` and the shell forwards to `MobileDeviceRegistrationService` to hit `POST /api/v1/devices/register` or `.../unregister` on the Laravel backend.
- **Android back button** — intercepted via `PopScope`; falls through WebView history first, then shows `showAppExitDialog`.
- **Download interception** — `onDownloadStartRequest` → `DownloadService.enqueue`, which copies the current WebView cookies into the download request headers so authenticated downloads work.
- **Connectivity / error overlays** — `_hasFatalError` + `_isOffline` drive `WebViewErrorView`; `_isInitialLoading` drives `InitialLoader` and is cleared on `onPageCommitVisible`.

### Services layer (`lib/services/`)
Constructed in `bootstrap()`, passed by reference, communicate via `ValueNotifier` / streams rather than any state-management package:
- `AppNavigationService` — holds global `navigatorKey` + `scaffoldMessengerKey` and a `pendingUrl` ValueNotifier. Notifications and the auth bridge push URLs into `pendingUrl`; `WebViewShellPage` listens and drives the WebView controller.
- `NotificationService` — initializes Firebase + `flutter_local_notifications`, routes taps through `AppNavigationService.openUrl(payload.url)`. The top-level `firebaseMessagingBackgroundHandler` and `onDidReceiveBackgroundNotificationResponse` are annotated `@pragma('vm:entry-point')` because they run in a background isolate — do not move them to instance methods.
- `MobileDeviceRegistrationService` — persists a stable device id + bearer token in `SharedPreferences`, posts the device payload (platform, FCM token, app version, locale, tz) to `AppConfig.apiBaseUri` on login and re-registers automatically on FCM `onTokenRefresh`.
- `ConnectivityService`, `AppInfoService` — thin wrappers around `connectivity_plus` / `package_info_plus`.

### Downloads (`lib/features/downloads/download_service.dart`)
Uses `flutter_downloader`, which requires a background isolate callback. `_downloadCallback` is a top-level `@pragma('vm:entry-point')` static; it talks to the UI isolate through `IsolateNameServer` + a named `ReceivePort` (`aloasta_download_port`). Progress is exposed as a `ValueNotifier<DownloadProgressUpdate?>` that the shell listens to for snackbars. On Android SDK < 29 storage permission is requested explicitly; on SDK ≥ 29 the scoped public `Download/<folder>` path is used directly.

## Conventions

- **Null-safe Dart 3**, `^3.6.1` SDK. Lints follow `flutter_lints` via `analysis_options.yaml` — no project-specific lint overrides yet.
- Portrait-only on mobile (`AppConfig.supportedOrientations`).
- No state-management package (Provider / Riverpod / Bloc). New cross-widget state should use `ValueNotifier` passed via constructor, consistent with the rest of the codebase.
- Platform-specific branches (`Platform.isAndroid` / `Platform.isIOS`) are fine — keep them local to the service that needs them rather than adding abstraction layers.
- Background / isolate entry points **must** be top-level or static and annotated `@pragma('vm:entry-point')` or the release build will tree-shake them.

## Re-skinning for a new client

When porting the shell to another website:
1. Edit `lib/config/app_config.dart` (display name, URIs, allowed domains, colors, support email, feature flags).
2. Replace `assets/branding/app_icon.png`, `splash_logo.png`, `notification_icon.png`.
3. Re-run `flutter_launcher_icons` and `flutter_native_splash:create`.
4. Change Android `applicationId` and iOS bundle id (currently both `com.aloasta.app`) before store release.
5. Re-run `flutterfire configure` if push is enabled, so the new package id gets its own Firebase app.
