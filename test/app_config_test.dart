import 'package:aloasta/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('base URL host is included in allowed domains', () {
    expect(
      AppConfig.allowedDomains.contains(AppConfig.baseUri.host),
      isTrue,
    );
  });
}
