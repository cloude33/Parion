import 'package:flutter/foundation.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Google Play sürümünü Remote Config üzerinden kontrol eder.
/// Firebase Console > Remote Config > latest_version parametresini
/// yayınlanan sürüm numarasına (örn. 1.0.21) güncellemeniz yeterlidir.
class UpdateCheckService {
  static const String playStoreUrl =
      'https://play.google.com/store/apps/details?id=com.bulut.wallet';
  static const String _versionKey = 'latest_version';

  Future<UpdateInfo?> checkForUpdate() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersion = packageInfo.version;

      final remoteConfig = FirebaseRemoteConfig.instance;
      await remoteConfig.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(seconds: 6),
          minimumFetchInterval: const Duration(hours: 6),
        ),
      );
      // Remote Config'e ulaşılamazsa güncelleme uyarısı gösterme.
      await remoteConfig.setDefaults({_versionKey: currentVersion});
      await remoteConfig.fetchAndActivate();

      final latestVersion = remoteConfig.getString(_versionKey).trim();
      if (latestVersion.isEmpty) return null;

      if (_isNewer(latestVersion, currentVersion)) {
        return UpdateInfo(
          currentVersion: currentVersion,
          latestVersion: latestVersion,
        );
      }
    } catch (e) {
      debugPrint('Sürüm kontrolü hatası: $e');
    }
    return null;
  }

  /// "1.0.21" > "1.0.20" karşılaştırması yapar.
  bool _isNewer(String latest, String current) {
    List<int> parse(String version) => version
        .split(RegExp(r'[.+]'))
        .map((part) => int.tryParse(part) ?? 0)
        .toList();

    final l = parse(latest);
    final c = parse(current);
    final length = l.length > c.length ? l.length : c.length;

    for (int i = 0; i < length; i++) {
      final lv = i < l.length ? l[i] : 0;
      final cv = i < c.length ? c[i] : 0;
      if (lv > cv) return true;
      if (lv < cv) return false;
    }
    return false;
  }

  Future<void> openPlayStore() async {
    final uri = Uri.parse(playStoreUrl);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}

class UpdateInfo {
  final String currentVersion;
  final String latestVersion;

  const UpdateInfo({
    required this.currentVersion,
    required this.latestVersion,
  });
}
