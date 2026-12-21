/// Araç ve araç kayıt (yakıt/bakım) modelleri.
///
/// Cüzdanım'daki araç modülünün karşılığı: araç başına yakıt dolumları
/// (litre, litre fiyatı, km), bakım ve diğer gider kayıtları tutulur.
library;

enum FuelType {
  gasoline('Benzin'),
  diesel('Dizel / Motorin'),
  lpg('LPG / Otogaz'),
  hybrid('Hibrit / Çift yakıt'),
  electric('Elektrik (EV)');

  const FuelType(this.labelTr);
  final String labelTr;

  static FuelType fromName(String? name) =>
      FuelType.values.firstWhere(
        (e) => e.name == name,
        orElse: () => FuelType.gasoline,
      );
}

enum FuelUnit {
  liter('Litre (L)'),
  gallon('Galon (gal)');

  const FuelUnit(this.labelTr);
  final String labelTr;

  static FuelUnit fromName(String? name) =>
      FuelUnit.values.firstWhere(
        (e) => e.name == name,
        orElse: () => FuelUnit.liter,
      );
}

enum VehicleLogType {
  fuel('Yakıt'),
  maintenance('Bakım'),
  other('Diğer');

  const VehicleLogType(this.labelTr);
  final String labelTr;

  static VehicleLogType fromName(String? name) =>
      VehicleLogType.values.firstWhere(
        (e) => e.name == name,
        orElse: () => VehicleLogType.fuel,
      );
}

class Vehicle {
  final String id;
  String name;
  String? brand;
  String? model;
  String? plate;
  int? year;
  FuelType fuelType;
  FuelUnit fuelUnit;

  /// Araç ilk eklendiğindeki kilometre.
  double initialMileage;

  /// Araç fotoğrafı (base64).
  String? photoBase64;

  /// Araç giderlerini genel işlemler listesinde göster.
  bool showInGeneralTransactions;

  /// Hatırlatıcı ve resmi tarihler.
  DateTime? inspectionDate;
  DateTime? kaskoDate;
  DateTime? trafficInsuranceDate;
  DateTime? mtvFirstInstallmentDate;
  DateTime? mtvSecondInstallmentDate;

  Vehicle({
    required this.id,
    required this.name,
    this.brand,
    this.model,
    this.plate,
    this.year,
    this.fuelType = FuelType.gasoline,
    this.fuelUnit = FuelUnit.liter,
    this.initialMileage = 0,
    this.photoBase64,
    this.showInGeneralTransactions = true,
    this.inspectionDate,
    this.kaskoDate,
    this.trafficInsuranceDate,
    this.mtvFirstInstallmentDate,
    this.mtvSecondInstallmentDate,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'brand': brand,
        'model': model,
        'plate': plate,
        'year': year,
        'fuelType': fuelType.name,
        'fuelUnit': fuelUnit.name,
        'initialMileage': initialMileage,
        'photoBase64': photoBase64,
        'showInGeneralTransactions': showInGeneralTransactions,
        'inspectionDate': inspectionDate?.toIso8601String(),
        'kaskoDate': kaskoDate?.toIso8601String(),
        'trafficInsuranceDate': trafficInsuranceDate?.toIso8601String(),
        'mtvFirstInstallmentDate': mtvFirstInstallmentDate?.toIso8601String(),
        'mtvSecondInstallmentDate': mtvSecondInstallmentDate?.toIso8601String(),
      };

  factory Vehicle.fromJson(Map<String, dynamic> json) => Vehicle(
        id: json['id'] as String,
        name: json['name'] as String? ?? '',
        brand: json['brand'] as String?,
        model: json['model'] as String?,
        plate: json['plate'] as String?,
        year: json['year'] as int?,
        fuelType: FuelType.fromName(json['fuelType'] as String?),
        fuelUnit: FuelUnit.fromName(json['fuelUnit'] as String?),
        initialMileage: (json['initialMileage'] as num?)?.toDouble() ?? 0,
        photoBase64: json['photoBase64'] as String?,
        showInGeneralTransactions:
            json['showInGeneralTransactions'] as bool? ?? true,
        inspectionDate: _parseDate(json['inspectionDate'] as String?),
        kaskoDate: _parseDate(json['kaskoDate'] as String?),
        trafficInsuranceDate:
            _parseDate(json['trafficInsuranceDate'] as String?),
        mtvFirstInstallmentDate:
            _parseDate(json['mtvFirstInstallmentDate'] as String?),
        mtvSecondInstallmentDate:
            _parseDate(json['mtvSecondInstallmentDate'] as String?),
      );

  static DateTime? _parseDate(String? value) {
    if (value == null || value.isEmpty) return null;
    return DateTime.tryParse(value);
  }
}

class VehicleLog {
  final String id;
  final String vehicleId;
  VehicleLogType type;

  /// Kayıt anındaki kilometre (odo).
  double mileage;

  /// Toplam tutar (TL).
  double amount;

  /// Yakıt kayıtlarında doldurulan litre.
  double? liters;

  /// Yakıt kayıtlarında litre fiyatı (TL/L) — tutar/litreden türetilir.
  double? pricePerLiter;

  String? description;
  DateTime date;

  VehicleLog({
    required this.id,
    required this.vehicleId,
    this.type = VehicleLogType.fuel,
    required this.mileage,
    required this.amount,
    this.liters,
    this.pricePerLiter,
    this.description,
    DateTime? date,
  }) : date = date ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'vehicleId': vehicleId,
        'type': type.name,
        'mileage': mileage,
        'amount': amount,
        'liters': liters,
        'pricePerLiter': pricePerLiter,
        'description': description,
        'date': date.toIso8601String(),
      };

  factory VehicleLog.fromJson(Map<String, dynamic> json) => VehicleLog(
        id: json['id'] as String,
        vehicleId: json['vehicleId'] as String,
        type: VehicleLogType.fromName(json['type'] as String?),
        mileage: (json['mileage'] as num?)?.toDouble() ?? 0,
        amount: (json['amount'] as num?)?.toDouble() ?? 0,
        liters: (json['liters'] as num?)?.toDouble(),
        pricePerLiter: (json['pricePerLiter'] as num?)?.toDouble(),
        description: json['description'] as String?,
        date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
      );
}

/// Araç istatistikleri — saf hesaplama, UI/servis bağımsız test edilebilir.
class VehicleStats {
  final double currentMileage;
  final double totalFuelCost;
  final double totalMaintenanceCost;
  final double totalCost;

  /// Litre/100km. Hesaplanamıyorsa null.
  final double? avgConsumptionPer100Km;

  const VehicleStats({
    required this.currentMileage,
    required this.totalFuelCost,
    required this.totalMaintenanceCost,
    required this.totalCost,
    this.avgConsumptionPer100Km,
  });

  static VehicleStats compute(Vehicle vehicle, List<VehicleLog> logs) {
    final fuelLogs = logs.where((l) => l.type == VehicleLogType.fuel).toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    double sumType(VehicleLogType t) => logs
        .where((l) => l.type == t)
        .fold(0.0, (s, l) => s + l.amount);

    final fuelCost = sumType(VehicleLogType.fuel);
    final maintCost = sumType(VehicleLogType.maintenance);
    final otherCost = sumType(VehicleLogType.other);
    final currentMileage = logs.isEmpty
        ? vehicle.initialMileage
        : logs.map((l) => l.mileage).reduce((a, b) => a > b ? a : b);

    double? consumption;
    // İlk dolum baz alınır: sonrasında eklenen litreler, kat edilen km'ye bölünür.
    final withLiters = fuelLogs.where((l) => (l.liters ?? 0) > 0).toList();
    if (withLiters.length >= 2) {
      final first = withLiters.first;
      final last = withLiters.last;
      final km = last.mileage - first.mileage;
      final liters =
          withLiters.skip(1).fold(0.0, (s, l) => s + (l.liters ?? 0));
      if (km > 0 && liters > 0) consumption = liters / km * 100;
    }

    return VehicleStats(
      currentMileage: currentMileage,
      totalFuelCost: fuelCost,
      totalMaintenanceCost: maintCost,
      totalCost: fuelCost + maintCost + otherCost,
      avgConsumptionPer100Km: consumption,
    );
  }
}
