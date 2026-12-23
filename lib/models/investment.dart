enum InvestmentType { stock, crypto, gold, silver, platinum, palladium, fund, etf }

extension InvestmentTypeX on InvestmentType {
  bool get isMetal =>
      this == InvestmentType.gold ||
      this == InvestmentType.silver ||
      this == InvestmentType.platinum ||
      this == InvestmentType.palladium;

  /// Ons başına USD fiyatı için ticker (gold-api.com).
  String? get metalTicker => switch (this) {
        InvestmentType.gold => 'XAU',
        InvestmentType.silver => 'XAG',
        InvestmentType.platinum => 'XPT',
        InvestmentType.palladium => 'XPD',
        _ => null,
      };
}

enum InvestmentCurrency { try_, usd, eur, gold }

/// Yatırım birimi. Altın/metal için gram, çeyrek, yarım, tam gibi
/// piyasa birimleri seçilebilir; [gramWeight] 24 ayar saf altın
/// karşılığıdır (işçilik hariç yaklaşık değer).
enum InvestmentUnit {
  adet('Adet', 0, 0),
  gram('Gram', 1.0, 1.0),
  ceyrek('Çeyrek', 1.75, 1.75 * 22 / 24),
  yarim('Yarım', 3.5, 3.5 * 22 / 24),
  tam('Tam', 7.0, 7.0 * 22 / 24),
  bilezik22('22 Ayar Bilezik', 22 / 24, 22 / 24);

  const InvestmentUnit(this.labelTr, this.priceWeight, this.gramWeight);

  final String labelTr;

  /// 24 ayar gram fiyatına göre birim fiyat çarpanı (işçilik hariç tahmin).
  final double priceWeight;

  /// 24 ayar saf altın karşılığı (gram).
  final double gramWeight;

  bool get isWeightBased => gramWeight > 0;

  static InvestmentUnit fromName(String? name, {bool isMetal = false}) {
    final match = InvestmentUnit.values.where((e) => e.name == name);
    if (match.isNotEmpty) return match.first;
    // Eski kayıtlarda birim yok: metal hesapları gram bazlıydı.
    return isMetal ? InvestmentUnit.gram : InvestmentUnit.adet;
  }
}

class Investment {
  final String id;
  InvestmentType type;
  String symbol;
  String name;
  double quantity;
  double buyPrice;
  InvestmentCurrency currency;
  double? currentPrice;
  DateTime buyDate;
  String? notes;
  String? portfolioId;

  /// Miktarın birimi (gram, çeyrek, adet...).
  InvestmentUnit unit;

  /// Bağlı hedef (isteğe bağlı) — kart üzerinde ilerleme gösterilir.
  String? goalId;

  Investment({
    required this.id,
    required this.type,
    required this.symbol,
    required this.name,
    required this.quantity,
    required this.buyPrice,
    this.currency = InvestmentCurrency.try_,
    this.currentPrice,
    DateTime? buyDate,
    this.notes,
    this.portfolioId,
    this.unit = InvestmentUnit.adet,
    this.goalId,
  }) : buyDate = buyDate ?? DateTime.now();

  /// 24 ayar gram altın karşılığı (yalnızca ağırlık bazlı birimlerde).
  double get gramEquivalent => unit.isWeightBased ? quantity * unit.gramWeight : 0;

  double get costBasis => quantity * buyPrice;
  double? get currentValue => currentPrice != null ? quantity * currentPrice! : null;
  double? get profitLoss => currentValue != null ? currentValue! - costBasis : null;
  double? get profitLossPercent {
    final pnl = profitLoss;
    return (pnl != null && costBasis > 0) ? ((pnl / costBasis) * 100) : null;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.name,
    'symbol': symbol,
    'name': name,
    'quantity': quantity,
    'buyPrice': buyPrice,
    'currency': currency.name,
    'currentPrice': currentPrice,
    'buyDate': buyDate.toIso8601String(),
    'notes': notes,
    'portfolioId': portfolioId,
    'unit': unit.name,
    'goalId': goalId,
  };

  factory Investment.fromJson(Map<String, dynamic> json) {
    final type = InvestmentType.values.firstWhere(
      (e) => e.name == json['type'],
      orElse: () => InvestmentType.gold,
    );
    return Investment(
      id: json['id'],
      type: type,
      symbol: json['symbol'],
      name: json['name'],
      quantity: (json['quantity'] as num).toDouble(),
      buyPrice: (json['buyPrice'] as num).toDouble(),
      currency: InvestmentCurrency.values.firstWhere(
        (e) => e.name == json['currency'],
        orElse: () => InvestmentCurrency.try_,
      ),
      currentPrice: (json['currentPrice'] as num?)?.toDouble(),
      buyDate: DateTime.parse(json['buyDate']),
      notes: json['notes'],
      portfolioId: json['portfolioId'],
      unit: InvestmentUnit.fromName(
        json['unit'] as String?,
        isMetal: type.isMetal,
      ),
      goalId: json['goalId'] as String?,
    );
  }

  Investment copyWith({
    InvestmentType? type,
    String? symbol,
    String? name,
    double? quantity,
    double? buyPrice,
    InvestmentCurrency? currency,
    double? currentPrice,
    DateTime? buyDate,
    String? notes,
    String? portfolioId,
    InvestmentUnit? unit,
    String? goalId,
    bool clearGoal = false,
  }) {
    return Investment(
      id: id,
      type: type ?? this.type,
      symbol: symbol ?? this.symbol,
      name: name ?? this.name,
      quantity: quantity ?? this.quantity,
      buyPrice: buyPrice ?? this.buyPrice,
      currency: currency ?? this.currency,
      currentPrice: currentPrice ?? this.currentPrice,
      buyDate: buyDate ?? this.buyDate,
      notes: notes ?? this.notes,
      portfolioId: portfolioId ?? this.portfolioId,
      unit: unit ?? this.unit,
      goalId: clearGoal ? null : (goalId ?? this.goalId),
    );
  }
}

enum InvestmentTxType {
  buy('Al'),
  sell('Sat');

  const InvestmentTxType(this.labelTr);
  final String labelTr;

  static InvestmentTxType fromName(String? name) =>
      InvestmentTxType.values.firstWhere(
        (e) => e.name == name,
        orElse: () => InvestmentTxType.buy,
      );
}

/// Bir yatırımdaki alım/satım kaydı (işlem geçmişi).
class InvestmentTransaction {
  final String id;
  final String investmentId;
  final String name;
  final String symbol;
  final InvestmentTxType type;
  final double quantity;
  final double price;
  final DateTime date;

  InvestmentTransaction({
    required this.id,
    required this.investmentId,
    required this.name,
    required this.symbol,
    required this.type,
    required this.quantity,
    required this.price,
    DateTime? date,
  }) : date = date ?? DateTime.now();

  double get total => quantity * price;

  Map<String, dynamic> toJson() => {
        'id': id,
        'investmentId': investmentId,
        'name': name,
        'symbol': symbol,
        'type': type.name,
        'quantity': quantity,
        'price': price,
        'date': date.toIso8601String(),
      };

  factory InvestmentTransaction.fromJson(Map<String, dynamic> json) =>
      InvestmentTransaction(
        id: json['id'],
        investmentId: json['investmentId'] ?? '',
        name: json['name'] ?? '',
        symbol: json['symbol'] ?? '',
        type: InvestmentTxType.fromName(json['type'] as String?),
        quantity: (json['quantity'] as num?)?.toDouble() ?? 0,
        price: (json['price'] as num?)?.toDouble() ?? 0,
        date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
      );
}
