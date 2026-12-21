import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart';
import 'data_service.dart';

/// Ana ekran widget'ına (Android: ParionWidgetProvider) özet veriyi yazar.
///
/// Toplam bakiye + bu ayın gelir/gider/genel durumu. Widget tıklanınca
/// uygulama açılır; veri yalnızca uygulama ön plandayken yenilenir
/// (sistem ayrıca 30 dakikada bir onUpdate çağırır).
class HomeWidgetService {
  static final _moneyFormat = NumberFormat('#,##0 ₺', 'tr_TR');
  static final _dateFormat = DateFormat('dd.MM.yyyy HH:mm');

  Future<void> update() async {
    try {
      final dataService = DataService();
      final wallets = await dataService.getWallets();
      final transactions = await dataService.getTransactions();

      final now = DateTime.now();
      final monthly = transactions.where(
        (t) => t.date.month == now.month && t.date.year == now.year,
      );
      final income = monthly
          .where((t) => t.type == 'income')
          .fold(0.0, (s, t) => s + t.amount);
      final expense = monthly
          .where((t) => t.type == 'expense')
          .fold(0.0, (s, t) => s + t.amount);
      final totalBalance =
          wallets.fold(0.0, (s, w) => s + w.balance);

      await HomeWidget.saveWidgetData<String>(
        'total_balance',
        _moneyFormat.format(totalBalance),
      );
      await HomeWidget.saveWidgetData<String>(
        'month_income',
        _moneyFormat.format(income),
      );
      await HomeWidget.saveWidgetData<String>(
        'month_expense',
        _moneyFormat.format(expense),
      );
      await HomeWidget.saveWidgetData<String>(
        'net_balance',
        _moneyFormat.format(income - expense),
      );
      await HomeWidget.saveWidgetData<String>(
        'updated_at',
        _dateFormat.format(now),
      );

      await HomeWidget.updateWidget(
        name: 'ParionWidget',
        androidName: 'ParionWidgetProvider',
        iOSName: 'ParionWidget',
      );
    } catch (e) {
      // Widget desteklenmeyen platformlarda (web/masaüstü) sessizce geç.
      debugPrint('HomeWidgetService: güncellenemedi: $e');
    }
  }
}
