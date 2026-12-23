import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import '../models/investment.dart';
import 'exchange_rate_service.dart';

class InvestmentService {
  static const String _boxName = 'investments';

  Future<Box> _getBox() async {
    if (Hive.isBoxOpen(_boxName)) {
      return Hive.box(_boxName);
    }
    return await Hive.openBox(_boxName);
  }

  Future<List<Investment>> getAll() async {
    final box = await _getBox();
    final values = box.values.cast<Map>().toList();
    return values.map((e) => Investment.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  Future<void> add(Investment investment) async {
    final box = await _getBox();
    await box.put(investment.id, investment.toJson());
  }

  Future<void> update(Investment investment) async {
    final box = await _getBox();
    await box.put(investment.id, investment.toJson());
  }

  Future<void> delete(String id) async {
    final box = await _getBox();
    await box.delete(id);
  }

  // --- İşlem geçmişi (alım/satım) ---
  static const String _txBoxName = 'investment_transactions';

  Future<Box> _getTxBox() async {
    if (Hive.isBoxOpen(_txBoxName)) return Hive.box(_txBoxName);
    return Hive.openBox(_txBoxName);
  }

  Future<List<InvestmentTransaction>> getTransactions({
    String? investmentId,
  }) async {
    final box = await _getTxBox();
    final list = box.values
        .cast<Map>()
        .map((e) =>
            InvestmentTransaction.fromJson(Map<String, dynamic>.from(e)))
        .where((t) => investmentId == null || t.investmentId == investmentId)
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  Future<void> addTransaction(InvestmentTransaction tx) async {
    final box = await _getTxBox();
    await box.put(tx.id, tx.toJson());
  }

  Future<void> deleteTransaction(String id) async {
    final box = await _getTxBox();
    await box.delete(id);
  }

  Future<double> fetchPrice(Investment investment) async {
    switch (investment.type) {
      case InvestmentType.crypto:
        return await _fetchCryptoPrice(investment.symbol);
      case InvestmentType.stock:
      case InvestmentType.fund:
      case InvestmentType.etf:
        return await _fetchStockPrice(investment.symbol);
      case InvestmentType.gold:
      case InvestmentType.silver:
      case InvestmentType.platinum:
      case InvestmentType.palladium:
        final ticker = investment.type.metalTicker;
        if (ticker == null) return 0;
        final gramPrice = await _fetchMetalPriceTryPerGram(ticker);
        // Çeyrek/yarım/tam gibi birimlerde fiyat, birim ağırlığıyla ölçeklenir.
        final factor =
            investment.unit.isWeightBased ? investment.unit.priceWeight : 1.0;
        return gramPrice * factor;
    }
  }

  /// Değerli metalin gram başına TL fiyatını döndürür.
  /// Kaynak: gold-api.com (ons başına USD) -> USD/TRY çevrimi -> gram dönüşümü.
  Future<double> _fetchMetalPriceTryPerGram(String ticker) async {
    try {
      final response = await http
          .get(Uri.parse('https://api.gold-api.com/price/$ticker'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return 0;
      final data = json.decode(response.body) as Map<String, dynamic>;
      final priceUsdPerOz = (data['price'] as num?)?.toDouble() ?? 0;
      if (priceUsdPerOz <= 0) return 0;
      final priceTryPerOz = await ExchangeRateService().convert(
        amount: priceUsdPerOz,
        from: 'USD',
        to: 'TRY',
      );
      if (priceTryPerOz == null || priceTryPerOz <= 0) return 0;
      const troyOzToGram = 31.1034768;
      return priceTryPerOz / troyOzToGram;
    } catch (e) {
      debugPrint('InvestmentService: Metal price error ($ticker): $e');
    }
    return 0;
  }

  Future<double> _fetchCryptoPrice(String symbol) async {
    final id = _cryptoId(symbol);
    if (id != null) {
      try {
        final response = await http
            .get(Uri.parse('https://api.coingecko.com/api/v3/simple/price?ids=$id&vs_currencies=try'))
            .timeout(const Duration(seconds: 10));
        if (response.statusCode == 200) {
          final data = json.decode(response.body) as Map<String, dynamic>;
          final price = (data[id]?['try'] as num?)?.toDouble();
          if (price != null && price > 0) return price;
        }
      } catch (e) {
        debugPrint('InvestmentService: Crypto price error: $e');
      }
    }
    // Statik listede olmayan veya fiyatı gelmeyen sembol için
    // CoinGecko market listesinden sembol eşleşmesiyle dene (örn. HYPE).
    return _fetchCryptoPriceBySymbol(symbol);
  }

  Future<double> _fetchCryptoPriceBySymbol(String symbol) async {
    if (symbol.trim().isEmpty) return 0;
    try {
      final response = await http
          .get(Uri.parse(
              'https://api.coingecko.com/api/v3/coins/markets?vs_currency=try&symbols=${Uri.encodeComponent(symbol.trim().toLowerCase())}'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final list = json.decode(response.body) as List;
        if (list.isNotEmpty) {
          final price = ((list.first as Map<String, dynamic>)['current_price'] as num?)?.toDouble();
          return price ?? 0;
        }
      }
    } catch (e) {
      debugPrint('InvestmentService: Crypto symbol price error ($symbol): $e');
    }
    return 0;
  }

  String? _cryptoId(String symbol) {
    const map = {
      'BTC': 'bitcoin',
      'ETH': 'ethereum',
      'BNB': 'binancecoin',
      'XRP': 'ripple',
      'ADA': 'cardano',
      'SOL': 'solana',
      'DOT': 'polkadot',
      'DOGE': 'dogecoin',
      'AVAX': 'avalanche-2',
      'MATIC': 'matic-network',
      'LINK': 'chainlink',
      'UNI': 'uniswap',
      'ATOM': 'cosmos',
      'LTC': 'litecoin',
      'BCH': 'bitcoin-cash',
      'TRX': 'tron',
      'NEAR': 'near',
      'APT': 'aptos',
      'ARB': 'arbitrum',
      'OP': 'optimism',
    };
    return map[symbol.toUpperCase()];
  }

  Future<double> _fetchStockPrice(String symbol) async {
    try {
      final response = await http
          .get(Uri.parse('https://query1.finance.yahoo.com/v8/finance/chart/${symbol.toUpperCase()}.IS'))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = json.decode(response.body) as Map<String, dynamic>;
        final result = data['chart']?['result'] as List?;
        if (result != null && result.isNotEmpty) {
          final meta = result[0] as Map<String, dynamic>;
          final price = (meta['meta']?['regularMarketPrice'] as num?)?.toDouble();
          return price ?? 0;
        }
      }
    } catch (e) {
      debugPrint('InvestmentService: Stock price error: $e');
    }
    return 0;
  }

  Future<void> updateAllPrices() async {
    final investments = await getAll();
    for (final inv in investments) {
      final price = await fetchPrice(inv);
      if (price > 0) {
        inv.currentPrice = price;
        await update(inv);
      }
    }
  }

  List<Map<String, String>> _cachedCryptoList = [];
  DateTime? _cryptoListFetched;

  Future<List<Map<String, String>>> fetchTopCryptos() async {
    if (_cachedCryptoList.isNotEmpty && _cryptoListFetched != null &&
        DateTime.now().difference(_cryptoListFetched!).inMinutes < 30) {
      return _cachedCryptoList;
    }

    try {
      final response = await http
          .get(Uri.parse('https://api.coingecko.com/api/v3/coins/markets?vs_currency=try&order=market_cap_desc&per_page=100&page=1'))
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final list = json.decode(response.body) as List;
        _cachedCryptoList = list.map((item) {
          final coin = item as Map<String, dynamic>;
          return {
            'symbol': (coin['symbol']?.toString() ?? '').toUpperCase(),
            'name': coin['name']?.toString() ?? '',
            'id': coin['id']?.toString() ?? '',
            'image': coin['image']?.toString() ?? '',
            'current_price': (coin['current_price'] as num?)?.toStringAsFixed(2) ?? '',
          };
        }).toList();
        _cryptoListFetched = DateTime.now();
        return _cachedCryptoList;
      }
    } catch (e) {
      debugPrint('InvestmentService: Crypto list error: $e');
    }
    return [];
  }
}
