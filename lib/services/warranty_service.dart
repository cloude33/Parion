import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/warranty_item.dart';
import 'notification_scheduler_service.dart';

/// Garanti öğelerini Hive'da saklar; bitişe 7 gün kala ve bitiş gününde
/// yerel bildirim planlar (NotificationSchedulerService üzerinden).
class WarrantyService {
  static const String _boxName = 'warranties';

  Future<Box> _open() async {
    if (Hive.isBoxOpen(_boxName)) return Hive.box(_boxName);
    return Hive.openBox(_boxName);
  }

  /// Öğe kimliğinden kararlı bildirim kimliği üretir (0..2^31).
  int _notificationId(String warrantyId, int offset) =>
      (warrantyId.hashCode & 0x3fffffff) + offset;

  Future<List<WarrantyItem>> getAll() async {
    final box = await _open();
    final items = box.values
        .cast<Map>()
        .map((e) => WarrantyItem.fromJson(Map<String, dynamic>.from(e)))
        .toList()
      ..sort((a, b) => a.warrantyEndDate.compareTo(b.warrantyEndDate));
    return items;
  }

  Future<void> save(WarrantyItem item) async {
    final box = await _open();
    await box.put(item.id, item.toJson());
    await _scheduleReminders(item);
  }

  Future<void> delete(String id) async {
    final box = await _open();
    await box.delete(id);
    final scheduler = NotificationSchedulerService();
    await scheduler.cancelNotification(_notificationId(id, 0));
    await scheduler.cancelNotification(_notificationId(id, 1));
  }

  Future<void> _scheduleReminders(WarrantyItem item) async {
    try {
      final scheduler = NotificationSchedulerService();
      // Eski planları temizle.
      await scheduler.cancelNotification(_notificationId(item.id, 0));
      await scheduler.cancelNotification(_notificationId(item.id, 1));

      final end = item.warrantyEndDate;
      final sevenDaysBefore = DateTime(
        end.year,
        end.month,
        end.day,
        9,
      ).subtract(const Duration(days: 7));
      final expiryDay = DateTime(end.year, end.month, end.day, 9);
      final now = DateTime.now();

      if (sevenDaysBefore.isAfter(now)) {
        await scheduler.scheduleNotification(
          id: _notificationId(item.id, 0),
          title: 'Garanti bitişine 7 gün kaldı',
          body:
              '${item.productName} garantisi ${end.day}.${end.month}.${end.year} tarihinde bitiyor.',
          scheduledDate: sevenDaysBefore,
          payload: 'warranty:${item.id}',
        );
      }
      if (expiryDay.isAfter(now)) {
        await scheduler.scheduleNotification(
          id: _notificationId(item.id, 1),
          title: 'Garanti bugün bitiyor',
          body: '${item.productName} garantisi bugün sona eriyor.',
          scheduledDate: expiryDay,
          payload: 'warranty:${item.id}',
        );
      }
    } catch (e) {
      debugPrint('WarrantyService: bildirim planlanamadı: $e');
    }
  }
}
