import 'package:hive_flutter/hive_flutter.dart';
import '../models/vehicle.dart';

/// Araç ve yakıt/bakım kayıtlarını Hive'da JSON harita olarak saklar
/// (InvestmentService ile aynı desen; adapter kodu gerekmez).
class VehicleService {
  static const String _vehiclesBox = 'vehicles';
  static const String _logsBox = 'vehicle_logs';

  Future<Box> _open(String name) async {
    if (Hive.isBoxOpen(name)) return Hive.box(name);
    return Hive.openBox(name);
  }

  // --- Araçlar ---
  Future<List<Vehicle>> getVehicles() async {
    final box = await _open(_vehiclesBox);
    return box.values
        .cast<Map>()
        .map((e) => Vehicle.fromJson(Map<String, dynamic>.from(e)))
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));
  }

  /// Plakanın daha önce kaydedilip kaydedilmediğini kontrol eder.
  /// Boşluklar ve büyük/küçük harf farkı dikkate alınmaz.
  /// Düzenleme sırasında aracın kendi plakası hariç tutulur.
  Future<bool> isPlateTaken(String plate, {String? excludeId}) async {
    final normalized = _normalizePlate(plate);
    if (normalized.isEmpty) return false;

    final box = await _open(_vehiclesBox);
    return box.values.cast<Map>().any((entry) {
      final map = Map<String, dynamic>.from(entry);
      if (excludeId != null && map['id'] == excludeId) return false;
      return _normalizePlate(map['plate'] as String? ?? '') == normalized;
    });
  }

  String _normalizePlate(String plate) =>
      plate.toUpperCase().replaceAll(RegExp(r'\s+'), '').trim();

  Future<void> saveVehicle(Vehicle vehicle) async {
    final box = await _open(_vehiclesBox);
    await box.put(vehicle.id, vehicle.toJson());
  }

  Future<void> deleteVehicle(String id) async {
    final box = await _open(_vehiclesBox);
    await box.delete(id);
    final logs = await _open(_logsBox);
    final keys = logs.keys
        .where((k) =>
            (logs.get(k) as Map?)?['vehicleId'] == id)
        .toList();
    await logs.deleteAll(keys);
  }

  // --- Kayıtlar ---
  Future<List<VehicleLog>> getLogs(String vehicleId) async {
    final box = await _open(_logsBox);
    final logs = box.values
        .cast<Map>()
        .map((e) => VehicleLog.fromJson(Map<String, dynamic>.from(e)))
        .where((l) => l.vehicleId == vehicleId)
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return logs;
  }

  Future<void> saveLog(VehicleLog log) async {
    final box = await _open(_logsBox);
    await box.put(log.id, log.toJson());
  }

  Future<void> deleteLog(String id) async {
    final box = await _open(_logsBox);
    await box.delete(id);
  }

  Future<VehicleStats> getStats(Vehicle vehicle) async {
    final logs = await getLogs(vehicle.id);
    return VehicleStats.compute(vehicle, logs);
  }
}
