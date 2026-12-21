import 'package:package_info_plus/package_info_plus.dart';

/// Uygulama sürümünün tek kaynağı: pubspec.yaml.
/// Hakkında ekranı ve ayarlar buradan okur; yayınlarda elle değişiklik gerekmez.
class AppVersionService {
  static PackageInfo? _cached;

  static Future<PackageInfo> get info async {
    _cached ??= await PackageInfo.fromPlatform();
    return _cached!;
  }

  /// Örn. "1.0.21 (21)"
  static Future<String> get display async {
    final info = await AppVersionService.info;
    return '${info.version} (${info.buildNumber})';
  }
}
