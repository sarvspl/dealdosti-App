class ApiConfig {
  ApiConfig._();

  /// Override at build/run time via:
  /// `flutter run --dart-define=API_BASE_URL=https://dealdosti.co.in/panel`
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');

  static String get baseUrl {
    if (_envBaseUrl.isNotEmpty) {
      return _envBaseUrl.replaceAll(RegExp(r'/+$'), '');
    }
    return 'https://dealdosti.co.in/panel';
  }

  static String resolveImageUrl(String? path) {
    if (path == null) return '';
    var trimmed = path.trim().replaceAll(r'\/', '/').replaceAll('"', '');
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return Uri.encodeFull(trimmed);
    }
    var clean = trimmed.replaceFirst(RegExp(r'^/+'), '');
    if (clean.startsWith('uploads/')) {
      clean = clean.substring('uploads/'.length);
    }
    return Uri.encodeFull('$baseUrl/uploads/$clean');
  }
}
