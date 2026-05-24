import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui';

import 'package:aloasta/config/app_config.dart';
import 'package:aloasta/services/app_info_service.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_downloader/flutter_downloader.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

class DownloadService {
  DownloadService._({
    required this.appInfo,
    required this.downloadDirectoryPath,
  }) {
    _bindBackgroundUpdates();
  }

  final AppInfoService appInfo;
  final String downloadDirectoryPath;

  final ReceivePort _receivePort = ReceivePort();
  final ValueNotifier<DownloadProgressUpdate?> updates = ValueNotifier(null);

  static const _portName = 'aloasta_download_port';

  static Future<void> initializePlugin() async {
    await FlutterDownloader.initialize(
      debug: kDebugMode,
      ignoreSsl: false,
    );
    await FlutterDownloader.registerCallback(_downloadCallback, step: 5);
  }

  static Future<DownloadService> create({
    required AppInfoService appInfo,
  }) async {
    final directory = await _resolveDirectory(appInfo.downloadDirectoryName);
    return DownloadService._(
      appInfo: appInfo,
      downloadDirectoryPath: directory.path,
    );
  }

  Future<String?> enqueue({
    required Uri url,
    String? suggestedFilename,
  }) async {
    if (!AppConfig.featureFlags.enableDownloads) {
      return null;
    }

    final permitted = await _ensureRequiredPermissions();
    if (!permitted) {
      updates.value = const DownloadProgressUpdate.permissionDenied();
      return null;
    }

    final cookies = await CookieManager.instance().getCookies(
      url: WebUri.uri(url),
    );

    final cookieHeader =
        cookies.map((cookie) => '${cookie.name}=${cookie.value}').join('; ');

    return FlutterDownloader.enqueue(
      url: url.toString(),
      savedDir: downloadDirectoryPath,
      fileName: suggestedFilename,
      headers: cookieHeader.isEmpty ? const {} : {'Cookie': cookieHeader},
      showNotification: true,
      openFileFromNotification: true,
      saveInPublicStorage: Platform.isAndroid,
    );
  }

  void dispose() {
    IsolateNameServer.removePortNameMapping(_portName);
    _receivePort.close();
    updates.dispose();
  }

  void _bindBackgroundUpdates() {
    IsolateNameServer.removePortNameMapping(_portName);
    IsolateNameServer.registerPortWithName(_receivePort.sendPort, _portName);
    _receivePort.listen((dynamic message) {
      if (message is! List<dynamic> || message.length < 3) {
        return;
      }

      final taskId = message[0] as String;
      final status = DownloadTaskStatus.fromInt(message[1] as int);
      final progress = message[2] as int;
      updates.value = DownloadProgressUpdate(
        taskId: taskId,
        status: status,
        progress: progress,
      );
    });
  }

  Future<bool> _ensureRequiredPermissions() async {
    if (!Platform.isAndroid) {
      return true;
    }

    final androidInfo = await DeviceInfoPlugin().androidInfo;
    if (androidInfo.version.sdkInt >= 29) {
      return true;
    }

    final storageStatus = await Permission.storage.request();
    return storageStatus.isGranted;
  }

  static Future<Directory> _resolveDirectory(String folderName) async {
    if (Platform.isAndroid) {
      final publicDir = Directory('/storage/emulated/0/Download/$folderName');
      if (!publicDir.existsSync()) {
        await publicDir.create(recursive: true);
      }
      return publicDir;
    }

    final fallback = await getDownloadsDirectory() ??
        await getApplicationDocumentsDirectory();
    final target =
        Directory('${fallback.path}${Platform.pathSeparator}$folderName');
    if (!target.existsSync()) {
      await target.create(recursive: true);
    }
    return target;
  }

  @pragma('vm:entry-point')
  static void _downloadCallback(String id, int status, int progress) {
    final sendPort = IsolateNameServer.lookupPortByName(_portName);
    sendPort?.send(<dynamic>[id, status, progress]);
  }
}

class DownloadProgressUpdate {
  const DownloadProgressUpdate({
    required this.taskId,
    required this.status,
    required this.progress,
    this.permissionDenied = false,
  });

  const DownloadProgressUpdate.permissionDenied()
      : taskId = '',
        status = DownloadTaskStatus.failed,
        progress = 0,
        permissionDenied = true;

  final String taskId;
  final DownloadTaskStatus status;
  final int progress;
  final bool permissionDenied;

  bool get isComplete => status == DownloadTaskStatus.complete;
  bool get isFailed => status == DownloadTaskStatus.failed;
}
