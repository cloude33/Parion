import 'package:flutter_test/flutter_test.dart';
import 'package:parion/models/investment.dart';

void main() {
  group('Investment hesaplamaları', () {
    Investment build({double? currentPrice, double quantity = 2, double buyPrice = 100}) {
      return Investment(
        id: 'i1',
        type: InvestmentType.crypto,
        symbol: 'BTC',
        name: 'Bitcoin',
        quantity: quantity,
        buyPrice: buyPrice,
        currentPrice: currentPrice,
      );
    }

    test('currentPrice null iken profitLoss ve yüzdesi null döner (çökmez)', () {
      final inv = build();
      expect(inv.profitLoss, isNull);
      expect(inv.profitLossPercent, isNull);
    });

    test('currentPrice varken kâr/zarar ve yüzde hesaplanır', () {
      final inv = build(currentPrice: 150);
      expect(inv.currentValue, 300);
      expect(inv.profitLoss, 100);
      expect(inv.profitLossPercent, 50);
    });

    test('maliyet 0 iken yüzde null döner', () {
      final inv = build(currentPrice: 150, quantity: 0);
      expect(inv.profitLossPercent, isNull);
    });

    test('24K gram karşılığı birim ağırlığından hesaplanır', () {
      final ceyrek = Investment(
        id: 'c1',
        type: InvestmentType.gold,
        symbol: 'CEYREK',
        name: 'Çeyrek Altın',
        quantity: 4,
        buyPrice: 5000,
        unit: InvestmentUnit.ceyrek,
      );
      expect(ceyrek.gramEquivalent, closeTo(4 * 1.75 * 22 / 24, 0.0001));

      final adet = Investment(
        id: 'a1',
        type: InvestmentType.crypto,
        symbol: 'BTC',
        name: 'Bitcoin',
        quantity: 1,
        buyPrice: 100,
      );
      expect(adet.gramEquivalent, 0);
    });

    test('JSON birim ve hedef bağını korur; eski kayıt gram varsayar', () {
      final inv = Investment.fromJson({
        'id': 'j1',
        'type': 'gold',
        'symbol': 'GRAM',
        'name': 'Gram Altın',
        'quantity': 2,
        'buyPrice': 100,
        'currency': 'try_',
        'buyDate': DateTime(2026, 1, 1).toIso8601String(),
        'goalId': 'g1',
      });
      expect(inv.unit, InvestmentUnit.gram);
      expect(inv.goalId, 'g1');

      final crypto = Investment.fromJson({
        'id': 'j2',
        'type': 'crypto',
        'symbol': 'BTC',
        'name': 'Bitcoin',
        'quantity': 1,
        'buyPrice': 100,
        'currency': 'try_',
        'buyDate': DateTime(2026, 1, 1).toIso8601String(),
      });
      expect(crypto.unit, InvestmentUnit.adet);
      expect(crypto.goalId, isNull);
    });

    test('işlem geçmişi JSON gidiş-dönüşü', () {
      final tx = InvestmentTransaction(
        id: 't1',
        investmentId: 'i1',
        name: 'Bitcoin',
        symbol: 'BTC',
        type: InvestmentTxType.sell,
        quantity: 0.5,
        price: 2000000,
        date: DateTime(2026, 6, 1),
      );
      final back = InvestmentTransaction.fromJson(tx.toJson());
      expect(back.investmentId, 'i1');
      expect(back.type, InvestmentTxType.sell);
      expect(back.quantity, 0.5);
      expect(back.total, 1000000);
      expect(back.date, DateTime(2026, 6, 1));
    });

    test('bilinmeyen tip JSON\'u gold olarak okunur', () {
      final inv = Investment.fromJson({
        'id': 'x',
        'type': 'removed_type',
        'symbol': 'GRAM',
        'name': 'Gram Altın',
        'quantity': 1,
        'buyPrice': 10,
        'currency': 'try_',
        'buyDate': DateTime(2026, 1, 1).toIso8601String(),
      });
      expect(inv.type, InvestmentType.gold);
    });
  });
}
