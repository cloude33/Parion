import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../models/investment.dart';
import '../services/investment_service.dart';
import 'add_investment_screen.dart';

class InvestmentDetailScreen extends StatefulWidget {
  final Investment investment;
  const InvestmentDetailScreen({super.key, required this.investment});

  @override
  State<InvestmentDetailScreen> createState() => _InvestmentDetailScreenState();
}

class _InvestmentDetailScreenState extends State<InvestmentDetailScreen> {
  final InvestmentService _service = InvestmentService();
  late Investment _inv;
  List<InvestmentTransaction> _transactions = [];
  bool _updating = false;
  bool _hidden = false;

  static final NumberFormat _format =
      NumberFormat.currency(locale: 'tr_TR', symbol: '₺', decimalDigits: 2);
  static final NumberFormat _number = NumberFormat('#,##0.##', 'tr_TR');
  static final DateFormat _date = DateFormat('dd.MM.yyyy');

  @override
  void initState() {
    super.initState();
    _inv = widget.investment;
    _loadTransactions();
  }

  Future<void> _loadTransactions() async {
    final list = await _service.getTransactions(investmentId: _inv.id);
    if (mounted) setState(() => _transactions = list);
  }

  String _money(double value) => _hidden ? '••••' : _format.format(value);

  Future<void> _refreshPrice() async {
    setState(() => _updating = true);
    final price = await _service.fetchPrice(_inv);
    if (price > 0) {
      _inv.currentPrice = price;
      await _service.update(_inv);
    }
    if (mounted) setState(() => _updating = false);
  }

  /// Alım/satım diyaloğu. [isBuy] false ise eldeki miktardan satış yapılır.
  Future<void> _trade({required bool isBuy}) async {
    final quantityCtrl = TextEditingController();
    final priceCtrl = TextEditingController(
      text: (_inv.currentPrice ?? _inv.buyPrice).toStringAsFixed(2),
    );
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isBuy ? 'Alım Ekle' : 'Satış Yap'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isBuy
                    ? 'Eldeki: ${_number.format(_inv.quantity)} ${_inv.unit.labelTr}'
                    : 'Satılabilir: ${_number.format(_inv.quantity)} ${_inv.unit.labelTr}',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: quantityCtrl,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Miktar (${_inv.unit.labelTr})',
                  border: const OutlineInputBorder(),
                ),
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                validator: (v) {
                  final q = double.tryParse((v ?? '').replaceAll(',', '.'));
                  if (q == null || q <= 0) return 'Geçerli miktar girin';
                  if (!isBuy && q > _inv.quantity) return 'Eldeki miktardan fazla';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: priceCtrl,
                decoration: const InputDecoration(
                  labelText: 'Birim Fiyat (₺)',
                  border: OutlineInputBorder(),
                ),
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                validator: (v) {
                  final p = double.tryParse((v ?? '').replaceAll(',', '.'));
                  return (p == null || p <= 0) ? 'Geçerli fiyat girin' : null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('İptal')),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: Text(isBuy ? 'Al' : 'Sat'),
          ),
        ],
      ),
    );

    if (result != true) return;
    final qty = double.tryParse(quantityCtrl.text.replaceAll(',', '.')) ?? 0;
    final price = double.tryParse(priceCtrl.text.replaceAll(',', '.')) ?? 0;
    if (qty <= 0 || price <= 0) return;

    if (isBuy) {
      final newQty = _inv.quantity + qty;
      _inv.buyPrice =
          newQty > 0 ? (_inv.costBasis + qty * price) / newQty : price;
      _inv.quantity = newQty;
    } else {
      _inv.quantity =
          (_inv.quantity - qty).clamp(0.0, double.infinity).toDouble();
    }
    await _service.update(_inv);
    await _service.addTransaction(InvestmentTransaction(
      id: const Uuid().v4(),
      investmentId: _inv.id,
      name: _inv.name,
      symbol: _inv.symbol,
      type: isBuy ? InvestmentTxType.buy : InvestmentTxType.sell,
      quantity: qty,
      price: price,
    ));
    await _loadTransactions();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final pnl = _inv.profitLoss;
    final pnlPercent = _inv.profitLossPercent;
    final isPositive = pnl != null && pnl >= 0;

    return Scaffold(
      appBar: AppBar(
        title: Text('${_inv.name} (${_inv.symbol})'),
        actions: [
          IconButton(
            icon: Icon(_hidden ? Icons.visibility_off : Icons.visibility),
            tooltip: _hidden ? 'Değerleri göster' : 'Değerleri gizle',
            onPressed: () => setState(() => _hidden = !_hidden),
          ),
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => AddInvestmentScreen(existing: _inv),
                ),
              );
              if (mounted) setState(() {});
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Text('Güncel Değer',
                        style: TextStyle(color: Colors.grey, fontSize: 13)),
                    const SizedBox(height: 4),
                    Text(_money(_inv.currentValue ?? _inv.costBasis),
                        style: const TextStyle(
                            fontSize: 32, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    if (pnl != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: (isPositive ? Colors.green : Colors.red)
                              .withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _hidden
                              ? '••••'
                              : '${isPositive ? '+' : ''}${_format.format(pnl)} '
                                  '(${pnlPercent?.toStringAsFixed(2) ?? '0'}%)',
                          style: TextStyle(
                              color: isPositive ? Colors.green : Colors.red,
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _trade(isBuy: true),
                    icon: const Icon(Icons.add),
                    label: const Text('Al'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _inv.quantity > 0
                        ? () => _trade(isBuy: false)
                        : null,
                    icon: const Icon(Icons.remove),
                    label: const Text('Sat'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _updating ? null : _refreshPrice,
                icon: _updating
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.refresh),
                label: Text(_updating ? 'Güncelleniyor...' : 'Fiyatı Güncelle'),
              ),
            ),
            const SizedBox(height: 24),
            Text('Detaylar',
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            _detailRow('Tür', _typeLabel(_inv.type)),
            _detailRow('Sembol', _inv.symbol),
            _detailRow('Miktar',
                '${_number.format(_inv.quantity)} ${_inv.unit.labelTr}'),
            if (_inv.unit.isWeightBased)
              _detailRow('Gram Karşılığı',
                  '${_number.format(_inv.gramEquivalent)} gr (24K)'),
            _detailRow('Alış Fiyatı', _money(_inv.buyPrice)),
            _detailRow('Maliyet', _money(_inv.costBasis)),
            _detailRow('Güncel Fiyat',
                _inv.currentPrice != null
                    ? _money(_inv.currentPrice!)
                    : 'Henüz sorgulanmadı'),
            _detailRow('Alış Tarihi', _date.format(_inv.buyDate)),
            if (_inv.notes != null && _inv.notes!.isNotEmpty)
              _detailRow('Notlar', _inv.notes!),
            const SizedBox(height: 24),
            Row(
              children: [
                Text('İşlem Geçmişi',
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold)),
                const Spacer(),
                Text('${_transactions.length} kayıt',
                    style: TextStyle(fontSize: 12, color: Colors.grey)),
              ],
            ),
            const SizedBox(height: 8),
            if (_transactions.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text('Henüz alım/satım kaydı yok.',
                    style: TextStyle(color: Colors.grey.shade500)),
              )
            else
              Card(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                child: Column(
                  children: _transactions
                      .map(
                        (t) => ListTile(
                          dense: true,
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor: (t.type == InvestmentTxType.buy
                                    ? Colors.blue
                                    : Colors.orange)
                                .withValues(alpha: 0.15),
                            child: Icon(
                              t.type == InvestmentTxType.buy
                                  ? Icons.south_west
                                  : Icons.north_east,
                              size: 16,
                              color: t.type == InvestmentTxType.buy
                                  ? Colors.blue
                                  : Colors.orange,
                            ),
                          ),
                          title: Text(
                            '${t.type.labelTr} · ${_number.format(t.quantity)} ${_inv.unit.labelTr}',
                            style: const TextStyle(fontSize: 13),
                          ),
                          subtitle: Text(
                            '${_date.format(t.date)} · ${_format.format(t.price)}/birim',
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: Text(
                            _hidden ? '••••' : _format.format(t.total),
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: t.type == InvestmentTxType.buy
                                  ? Colors.blue
                                  : Colors.orange,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey)),
          Flexible(
            child: Text(value,
                textAlign: TextAlign.end,
                style: const TextStyle(fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }

  String _typeLabel(InvestmentType type) {
    switch (type) {
      case InvestmentType.crypto:
        return 'Kripto Para';
      case InvestmentType.stock:
        return 'Hisse Senedi';
      case InvestmentType.gold:
        return 'Altın';
      case InvestmentType.silver:
        return 'Gümüş';
      case InvestmentType.platinum:
        return 'Platin';
      case InvestmentType.palladium:
        return 'Paladyum';
      case InvestmentType.fund:
        return 'Fon';
      case InvestmentType.etf:
        return 'ETF';
    }
  }
}
