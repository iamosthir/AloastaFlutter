class UrlUtils {
  const UrlUtils._();

  static bool isSpecialScheme(Uri uri) {
    return <String>{
      'tel',
      'mailto',
      'sms',
      'whatsapp',
      'geo',
      'maps',
      'market',
      'intent',
    }.contains(uri.scheme);
  }

  static bool isBrowserCompatible(Uri uri) {
    return <String>{
      'http',
      'https',
      'about',
      'data',
      'file',
      'javascript',
      'chrome',
    }.contains(uri.scheme);
  }
}
