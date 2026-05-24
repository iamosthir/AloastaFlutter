import 'package:package_info_plus/package_info_plus.dart';

class AppInfoService {
  const AppInfoService._({
    required this.packageName,
    required this.version,
    required this.buildNumber,
    required this.appName,
  });

  final String packageName;
  final String version;
  final String buildNumber;
  final String appName;

  String get downloadDirectoryName =>
      appName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');

  static Future<AppInfoService> create() async {
    final packageInfo = await PackageInfo.fromPlatform();
    return AppInfoService._(
      packageName: packageInfo.packageName,
      version: packageInfo.version,
      buildNumber: packageInfo.buildNumber,
      appName: packageInfo.appName,
    );
  }
}
