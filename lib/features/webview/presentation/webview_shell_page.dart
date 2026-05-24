import 'dart:async';
import 'dart:io';

import 'package:aloasta/config/app_config.dart';
import 'package:aloasta/core/url_utils.dart';
import 'package:aloasta/features/downloads/download_service.dart';
import 'package:aloasta/features/splash/splash.dart';
import 'package:aloasta/services/app_info_service.dart';
import 'package:aloasta/services/app_navigation_service.dart';
import 'package:aloasta/services/connectivity_service.dart';
import 'package:aloasta/services/mobile_device_registration_service.dart';
import 'package:aloasta/services/notification_service.dart';
import 'package:aloasta/widgets/app_exit_dialog.dart';
import 'package:aloasta/widgets/initial_loader.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_downloader/flutter_downloader.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';

import 'webview_error_view.dart';

class WebViewShellPage extends StatefulWidget {
  const WebViewShellPage({
    required this.appInfo,
    required this.connectivityService,
    required this.downloadService,
    required this.mobileDeviceRegistrationService,
    required this.navigationService,
    required this.notificationService,
    super.key,
  });

  final AppInfoService appInfo;
  final ConnectivityService connectivityService;
  final DownloadService downloadService;
  final MobileDeviceRegistrationService mobileDeviceRegistrationService;
  final AppNavigationService navigationService;
  final NotificationService notificationService;

  @override
  State<WebViewShellPage> createState() => _WebViewShellPageState();
}

class _WebViewShellPageState extends State<WebViewShellPage> {
  static const SystemUiOverlayStyle _systemUiOverlayStyle =
      SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    systemNavigationBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
  );

  InAppWebViewController? _controller;
  PullToRefreshController? _pullToRefreshController;
  StreamSubscription<bool>? _connectivitySubscription;

  bool _isInitialLoading = true;
  bool _isOffline = false;
  bool _hasFatalError = false;
  String? _errorMessage;
  Uri _currentUri = AppConfig.baseUri;

  InAppWebViewSettings get _settings => InAppWebViewSettings(
        isInspectable:
            kDebugMode && AppConfig.featureFlags.enableDebugWebViewLogging,
        javaScriptEnabled: true,
        domStorageEnabled: true,
        allowsInlineMediaPlayback: true,
        mediaPlaybackRequiresUserGesture: false,
        supportZoom: false,
        transparentBackground: false,
        disableContextMenu: false,
        useShouldOverrideUrlLoading: true,
        useOnDownloadStart: true,
        disableDefaultErrorPage: true,
        iframeAllow:
            'camera; microphone; autoplay; clipboard-read; clipboard-write',
        iframeAllowFullscreen: true,
        allowsBackForwardNavigationGestures: true,
      );

  @override
  void initState() {
    super.initState();
    _buildPullToRefreshController();
    _listenToConnectivity();
    widget.navigationService.pendingUrl.addListener(_handlePendingUrl);
    widget.downloadService.updates.addListener(_handleDownloadUpdate);
  }

  @override
  void dispose() {
    _connectivitySubscription?.cancel();
    widget.navigationService.pendingUrl.removeListener(_handlePendingUrl);
    widget.downloadService.updates.removeListener(_handleDownloadUpdate);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) {
          return;
        }
        await _handleBackPressed();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: _systemUiOverlayStyle,
        child: Scaffold(
          backgroundColor: Colors.white,
          resizeToAvoidBottomInset: true,
          body: SplashFade(
            child: Stack(
              fit: StackFit.expand,
              children: [
                SafeArea(
                  bottom: false,
                  child: InAppWebView(
                    initialUrlRequest:
                        URLRequest(url: WebUri.uri(AppConfig.baseUri)),
                    initialSettings: _settings,
                    pullToRefreshController: _pullToRefreshController,
                    onWebViewCreated: (controller) {
                      _controller = controller;
                      controller.addJavaScriptHandler(
                        handlerName: AppConfig.authBridgeHandlerName,
                        callback: (arguments) async {
                          final rawPayload =
                              arguments.isNotEmpty ? arguments.first : null;

                          if (rawPayload is! Map) {
                            return {'success': false};
                          }

                          final payload = Map<String, dynamic>.from(
                            rawPayload.cast<String, dynamic>(),
                          );
                          final type = payload['type'] as String? ?? '';
                          final token = payload['token'] as String?;

                          if ((type == 'login' ||
                                  type == 'register' ||
                                  type == 'sync') &&
                              token != null &&
                              token.isNotEmpty) {
                            await widget.mobileDeviceRegistrationService
                                .registerAuthenticatedDevice(token);
                            return {'success': true};
                          }

                          if (type == 'logout') {
                            await widget.mobileDeviceRegistrationService
                                .unregisterDevice();
                            return {'success': true};
                          }

                          return {'success': false};
                        },
                      );
                      _handlePendingUrl();
                    },
                    onLoadStart: (controller, uri) {
                      if (uri != null) {
                        setState(() {
                          _currentUri = Uri.parse(uri.toString());
                          _hasFatalError = false;
                          _errorMessage = null;
                        });
                      }
                    },
                    onPageCommitVisible: (controller, uri) {
                      if (!mounted) {
                        return;
                      }
                      setState(() {
                        _isInitialLoading = false;
                        _hasFatalError = false;
                      });
                    },
                    onLoadStop: (controller, uri) async {
                      await _pullToRefreshController?.endRefreshing();
                      if (!mounted) {
                        return;
                      }
                      setState(() {
                        _isInitialLoading = false;
                        if (uri != null) {
                          _currentUri = Uri.parse(uri.toString());
                        }
                      });
                    },
                    onReceivedError: (controller, request, error) async {
                      await _pullToRefreshController?.endRefreshing();
                      if (request.isForMainFrame != true) {
                        return;
                      }

                      if (!mounted) {
                        return;
                      }

                      setState(() {
                        _isInitialLoading = false;
                        _hasFatalError = true;
                        _errorMessage = error.description.isEmpty
                            ? 'The page could not be loaded.'
                            : error.description;
                      });
                    },
                    onReceivedHttpError:
                        (controller, request, errorResponse) async {
                      if (request.isForMainFrame != true) {
                        return;
                      }

                      await _pullToRefreshController?.endRefreshing();
                      if (!mounted) {
                        return;
                      }

                      setState(() {
                        _hasFatalError = true;
                        _isInitialLoading = false;
                        _errorMessage =
                            'Server error ${errorResponse.statusCode}'.trim();
                      });
                    },
                    onReceivedServerTrustAuthRequest:
                        (controller, challenge) async {
                      return ServerTrustAuthResponse(
                        action: ServerTrustAuthResponseAction.CANCEL,
                      );
                    },
                    onPermissionRequest: (controller, request) async {
                      return PermissionResponse(
                        resources: request.resources,
                        action: PermissionResponseAction.GRANT,
                      );
                    },
                    onGeolocationPermissionsShowPrompt:
                        (controller, origin) async {
                      return GeolocationPermissionShowPromptResponse(
                        origin: origin,
                        allow: true,
                        retain: true,
                      );
                    },
                    onConsoleMessage: (controller, consoleMessage) {
                      if (kDebugMode &&
                          AppConfig.featureFlags.enableDebugWebViewLogging) {
                        debugPrint(
                            'WEB ${consoleMessage.messageLevel}: ${consoleMessage.message}');
                      }
                    },
                    shouldOverrideUrlLoading:
                        (controller, navigationAction) async {
                      final uri = navigationAction.request.url;
                      if (uri == null) {
                        return NavigationActionPolicy.ALLOW;
                      }

                      return _handleUriNavigation(Uri.parse(uri.toString()));
                    },
                    onCreateWindow: (controller, createWindowAction) async {
                      final uri = createWindowAction.request.url;
                      if (uri == null) {
                        return false;
                      }

                      final parsedUri = Uri.parse(uri.toString());
                      final policy = await _handleUriNavigation(parsedUri);
                      if (policy == NavigationActionPolicy.ALLOW) {
                        await controller.loadUrl(
                          urlRequest: URLRequest(url: WebUri.uri(parsedUri)),
                        );
                      }

                      return false;
                    },
                    onDownloadStartRequest: (controller, request) async {
                      await _handleDownloadStart(request);
                    },
                    onProgressChanged: (controller, progress) async {
                      if (progress >= 100) {
                        await _pullToRefreshController?.endRefreshing();
                      }
                    },
                    onUpdateVisitedHistory: (controller, uri, isReload) {
                      if (uri == null || !mounted) {
                        return;
                      }
                      setState(() {
                        _currentUri = Uri.parse(uri.toString());
                      });
                    },
                  ),
                ),
                if (_hasFatalError)
                  WebViewErrorView(
                    title:
                        _isOffline ? 'You are offline' : 'Unable to open page',
                    message: _isOffline
                        ? 'Check your connection and try again.'
                        : (_errorMessage ??
                            'Something went wrong while loading the website.'),
                    onRetry: _reloadCurrentPage,
                  ),
                if (_isInitialLoading) const InitialLoader(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleBackPressed() async {
    final controller = _controller;
    if (controller != null && await controller.canGoBack()) {
      await controller.goBack();
      return;
    }

    if (!Platform.isAndroid || !mounted) {
      return;
    }

    final shouldExit = await showAppExitDialog(context);
    if (shouldExit == true && mounted) {
      Navigator.of(context).maybePop();
    }
  }

  Future<NavigationActionPolicy> _handleUriNavigation(Uri uri) async {
    if (UrlUtils.isSpecialScheme(uri) || !UrlUtils.isBrowserCompatible(uri)) {
      await _launchExternally(uri);
      return NavigationActionPolicy.CANCEL;
    }

    if (AppConfig.isHttpScheme(uri.scheme) && !AppConfig.isAllowedUri(uri)) {
      await _launchExternally(uri);
      return NavigationActionPolicy.CANCEL;
    }

    return NavigationActionPolicy.ALLOW;
  }

  Future<void> _handleDownloadStart(DownloadStartRequest request) async {
    if (!AppConfig.featureFlags.enableDownloads) {
      return;
    }

    final rawUrl = request.url.toString();
    final uri = Uri.tryParse(rawUrl);
    if (uri == null) {
      return;
    }

    await widget.downloadService.enqueue(
      url: uri,
      suggestedFilename: request.suggestedFilename,
    );
  }

  Future<void> _launchExternally(Uri uri) async {
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      _showSnackBar('Could not open ${uri.scheme} link.');
    }
  }

  Future<void> _reloadCurrentPage() async {
    setState(() {
      _isInitialLoading = true;
      _hasFatalError = false;
      _errorMessage = null;
    });

    await _controller?.loadUrl(
      urlRequest: URLRequest(url: WebUri.uri(_currentUri)),
    );
  }

  void _buildPullToRefreshController() {
    if (!AppConfig.featureFlags.enablePullToRefresh ||
        kIsWeb ||
        !<TargetPlatform>[TargetPlatform.android, TargetPlatform.iOS]
            .contains(defaultTargetPlatform)) {
      _pullToRefreshController = null;
      return;
    }

    _pullToRefreshController = PullToRefreshController(
      settings: PullToRefreshSettings(color: AppConfig.primaryColor),
      onRefresh: () async {
        if (defaultTargetPlatform == TargetPlatform.iOS) {
          final url = await _controller?.getUrl();
          await _controller?.loadUrl(urlRequest: URLRequest(url: url));
          return;
        }

        await _controller?.reload();
      },
    );
  }

  void _handlePendingUrl() {
    final nextUrl = widget.navigationService.pendingUrl.value;
    if (nextUrl == null || _controller == null) {
      return;
    }

    widget.navigationService.clearPendingUrl();
    _controller?.loadUrl(
      urlRequest: URLRequest(url: WebUri.uri(nextUrl)),
    );
  }

  void _handleDownloadUpdate() {
    final update = widget.downloadService.updates.value;
    if (update == null) {
      return;
    }

    if (update.permissionDenied) {
      _showSnackBar('Storage permission is required to save this file.');
      return;
    }

    if (update.isComplete) {
      _showSnackBar('Download complete.');
      return;
    }

    if (update.isFailed) {
      _showSnackBar('Download failed. Please try again.');
      return;
    }

    if (update.status == DownloadTaskStatus.running && update.progress == 0) {
      _showSnackBar('Download started.');
    }
  }

  void _listenToConnectivity() {
    _connectivitySubscription =
        widget.connectivityService.connectionStream.listen((isOnline) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isOffline = !isOnline;
      });
    });
  }

  void _showSnackBar(String message) {
    widget.navigationService.scaffoldMessengerKey.currentState?.showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}
