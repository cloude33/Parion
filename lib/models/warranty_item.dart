/// Garanti takibi öğesi (ürün garantisi bitiş tarihi + hatırlatma).
library;

class WarrantyItem {
  final String id;
  String productName;
  String? brand;
  DateTime purchaseDate;
  DateTime warrantyEndDate;
  String? store;
  String? notes;
  double? price;

  WarrantyItem({
    required this.id,
    required this.productName,
    this.brand,
    required this.purchaseDate,
    required this.warrantyEndDate,
    this.store,
    this.notes,
    this.price,
  });

  bool get isExpired => DateTime.now().isAfter(warrantyEndDate);

  /// Bitişe kalan gün (negatif = süresi dolalı gün sayısı).
  int get daysLeft {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final end = DateTime(
      warrantyEndDate.year,
      warrantyEndDate.month,
      warrantyEndDate.day,
    );
    return end.difference(today).inDays;
  }

  int get warrantyMonths {
    final months = (warrantyEndDate.year - purchaseDate.year) * 12 +
        (warrantyEndDate.month - purchaseDate.month);
    return months < 0 ? 0 : months;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'productName': productName,
        'brand': brand,
        'purchaseDate': purchaseDate.toIso8601String(),
        'warrantyEndDate': warrantyEndDate.toIso8601String(),
        'store': store,
        'notes': notes,
        'price': price,
      };

  factory WarrantyItem.fromJson(Map<String, dynamic> json) => WarrantyItem(
        id: json['id'] as String,
        productName: json['productName'] as String? ?? '',
        brand: json['brand'] as String?,
        purchaseDate:
            DateTime.tryParse(json['purchaseDate'] as String? ?? '') ??
                DateTime.now(),
        warrantyEndDate:
            DateTime.tryParse(json['warrantyEndDate'] as String? ?? '') ??
                DateTime.now(),
        store: json['store'] as String?,
        notes: json['notes'] as String?,
        price: (json['price'] as num?)?.toDouble(),
      );
}
