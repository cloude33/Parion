import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/goal.dart';
import '../models/investment.dart';
import '../services/data_service.dart';
import '../services/investment_service.dart';
import '../widgets/common/premium_icon.dart';
import 'investment_detail_screen.dart';
import 'add_investment_screen.dart';

enum _SortMode {
  defaultValue('Varsayılan'),
  value('Değer'),
  profit('Kâr/Zarar'),
  name('Ad');

  const _SortMode(this.labelTr);
  final String labelTr;
}

class InvestmentListScreen extends StatefulWidget {
  const InvestmentListScreen({super.key});

  @override
  State<InvestmentListScreen> createState() => _InvestmentListScreenState();
}

class _InvestmentListScreenState extends State<InvestmentListScreen> {
  final InvestmentService _service = InvestmentService();
  List<Investment> _investments = [];
  Map<String, Goal> _goals = {};
  bool _loading = true;
  bool _refreshing = false;
  bool _hidden = false;
  InvestmentType? _filterType;
  _SortMode _sort = _SortMode.defaultValue;

  static final NumberFormat _format =
      NumberFormat.currency(locale: 'tr_TR', symbol: '₺', decimalDigits: 2);
  static final NumberFormat _number = NumberFormat('#,##0.##', 'tr_TR');

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final investments = await _service.getAll();
    Map<String, Goal> goals = {};
    try {
      final list = await DataService().getGoals();
      goals = {for (final g in list) g.id: g};
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _investments = investments;
      _goals = goals;
      _loading = false;
    });
  }

  Future<void> _refresh() async {
    setState(() => _refreshing = true);
    await _service.updateAllPrices();
    await _load();
    if (mounted) setState(() => _refreshing = false);
  }

  Future<void> _delete(Investment inv) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yatırımı Sil'),
        content: Text('${inv.name} (${inv.symbol}) silinsin mi?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('İptal')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Sil')),
        ],
      ),
    );
    if (confirm == true) {
      await _service.delete(inv.id);
      await _load();
    }
  }

  String _money(double value) => _hidden ? '••••' : _format.format(value);

  List<Investment> get _visibleInvestments {
    final list = _filterType == null
        ? [..._investments]
        : _investments.where((i) => i.type == _filterType).toList();
    switch (_sort) {
      case _SortMode.defaultValue:
        break;
      case _SortMode.value:
        list.sort((a, b) => (b.currentValue ?? b.costBasis)
            .compareTo(a.currentValue ?? a.costBasis));
      case _SortMode.profit:
        list.sort((a, b) => (b.profitLoss ?? 0).compareTo(a.profitLoss ?? 0));
      case _SortMode.name:
        list.sort((a, b) => a.name.compareTo(b.name));
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Yatırımlar'),
        actions: [
          IconButton(
            icon: Icon(_hidden ? Icons.visibility_off : Icons.visibility),
            tooltip: _hidden ? 'Değerleri göster' : 'Değerleri gizle',
            onPressed: () => setState(() => _hidden = !_hidden),
          ),
          PopupMenuButton<_SortMode>(
            icon: const Icon(Icons.sort),
            tooltip: 'Sırala',
            initialValue: _sort,
            onSelected: (v) => setState(() => _sort = v),
            itemBuilder: (context) => _SortMode.values
                .map((m) => PopupMenuItem(value: m, child: Text(m.labelTr)))
                .toList(),
          ),
          if (_refreshing)
            const Padding(
              padding: EdgeInsets.all(12),
              child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else
            IconButton(icon: const Icon(Icons.refresh), onPressed: _refresh),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _investments.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.trending_up,
                          size: 64, color: Colors.grey.shade300),
                      const SizedBox(height: 12),
                      Text('Henüz yatırım eklenmemiş',
                          style: TextStyle(color: Colors.grey, fontSize: 16)),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: () => _addInvestment(),
                        icon: const Icon(Icons.add),
                        label: const Text('Yatırım Ekle'),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView(
                    padding: const EdgeInsets.all(12),
                    children: [
                      _buildPortfolioSummary(),
                      const SizedBox(height: 8),
                      _buildFilterChips(),
                      const SizedBox(height: 4),
                      ..._visibleInvestments
                          .map((inv) => _buildInvestmentCard(inv)),
                      if (_visibleInvestments.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(32),
                          child: Center(
                            child: Text(
                              'Bu türde yatırım yok',
                              style: TextStyle(color: Colors.grey.shade500),
                            ),
                          ),
                        ),
                      const SizedBox(height: 72),
                    ],
                  ),
                ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _addInvestment(),
        child: const Icon(Icons.add),
      ),
    );
  }

  // --- Portföy özeti ---

  Widget _buildPortfolioSummary() {
    final totalCost =
        _investments.fold<double>(0, (s, i) => s + i.costBasis);
    // Güncel fiyatı henüz sorgulanmamış yatırımlar maliyet üzerinden sayılır;
    // aksi halde portföy değeri 0 görünüp sahte -%100 kayıp üretiyordu.
    final totalValue = _investments
        .fold<double>(0, (s, i) => s + (i.currentValue ?? i.costBasis));
    final totalPnL = totalValue - totalCost;
    final pnlPercent = totalCost > 0 ? (totalPnL / totalCost) * 100 : 0.0;
    final isPositive = totalPnL >= 0;
    final totalGram = _investments
        .where((i) => i.type.isMetal)
        .fold<double>(0, (s, i) => s + i.gramEquivalent);

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text('Portföy Değeri',
                style: TextStyle(color: Colors.grey, fontSize: 13)),
            const SizedBox(height: 4),
            Text(_money(totalValue),
                style: const TextStyle(
                    fontSize: 28, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: (isPositive ? Colors.green : Colors.red)
                    .withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                _hidden
                    ? '••••'
                    : '${isPositive ? '▲' : '▼'} ${_format.format(totalPnL.abs())} '
                        '(${isPositive ? '+' : '-'}${pnlPercent.toStringAsFixed(2)}%)',
                style: TextStyle(
                  color: isPositive ? Colors.green : Colors.red,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _metric('Maliyet', _money(totalCost), Colors.grey),
                _metric('K/Z', _money(totalPnL),
                    isPositive ? Colors.green : Colors.red),
                _metric('Getiri',
                    _hidden ? '••••' : '${pnlPercent.toStringAsFixed(1)}%',
                    isPositive ? Colors.green : Colors.red),
              ],
            ),
            if (totalGram > 0) ...[
              const Divider(height: 24),
              Row(
                children: [
                  Icon(Icons.scale_outlined, size: 16, color: Colors.grey.shade600),
                  const SizedBox(width: 6),
                  Text('Toplam Gram (24K)',
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
                  const Spacer(),
                  Text(_hidden ? '••••' : '${_number.format(totalGram)} gr',
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 13)),
                ],
              ),
            ],
            if (_investments.isNotEmpty) ...[
              const Divider(height: 24),
              _buildAllocation(),
            ],
          ],
        ),
      ),
    );
  }

  /// Tür bazında dağılım: halka grafik + yüzdelik kırılım.
  Widget _buildAllocation() {
    final byType = <InvestmentType, double>{};
    for (final inv in _investments) {
      final value = inv.currentValue ?? inv.costBasis;
      if (value <= 0) continue;
      byType.update(inv.type, (v) => v + value, ifAbsent: () => value);
    }
    if (byType.isEmpty) return const SizedBox.shrink();
    final total = byType.values.fold<double>(0, (s, v) => s + v);
    final entries = byType.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 160,
          child: Row(
            children: [
              Expanded(
                flex: 4,
                child: PieChart(
                  PieChartData(
                    sectionsSpace: 2,
                    centerSpaceRadius: 38,
                    startDegreeOffset: -90,
                    sections: entries
                        .map((e) => PieChartSectionData(
                              value: e.value,
                              color: _typeColor(e.key),
                              radius: 22,
                              showTitle: false,
                            ))
                        .toList(),
                  ),
                ),
              ),
              Expanded(
                flex: 5,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: entries
                      .map((e) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              children: [
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: _typeColor(e.key),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    _typeLabel(e.key),
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                                Text(
                                  _hidden
                                      ? '••••'
                                      : '%${(e.value / total * 100).toStringAsFixed(1)}',
                                  style: const TextStyle(
                                      fontSize: 11, color: Colors.grey),
                                ),
                              ],
                            ),
                          ))
                      .toList(),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _metric(String label, String value, Color color) {
    return Column(
      children: [
        Text(label, style: TextStyle(fontSize: 11, color: Colors.grey)),
        const SizedBox(height: 2),
        Text(value,
            style: TextStyle(
                fontSize: 14, fontWeight: FontWeight.bold, color: color)),
      ],
    );
  }

  // --- Filtre ---

  Widget _buildFilterChips() {
    final types = <InvestmentType>{for (final i in _investments) i.type};
    if (types.isEmpty) return const SizedBox.shrink();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: FilterChip(
              label: const Text('Tümü'),
              selected: _filterType == null,
              onSelected: (_) => setState(() => _filterType = null),
            ),
          ),
          ...types.map(
            (t) => Padding(
              padding: const EdgeInsets.only(right: 6),
              child: FilterChip(
                label: Text(_typeLabel(t)),
                selected: _filterType == t,
                onSelected: (_) => setState(
                    () => _filterType = _filterType == t ? null : t),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- Yatırım kartı ---

  Widget _buildInvestmentCard(Investment inv) {
    final pnl = inv.profitLoss;
    final pnlPercent = inv.profitLossPercent;
    final isPositive = pnl != null && pnl >= 0;
    final goal = inv.goalId != null ? _goals[inv.goalId] : null;
    final unitLabel =
        inv.unit.isWeightBased && inv.type.isMetal ? ' ${inv.unit.labelTr}' : ' adet';

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => InvestmentDetailScreen(investment: inv),
            ),
          );
          _load();
        },
        onLongPress: () => _delete(inv),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            children: [
              Row(
                children: [
                  PremiumIcon(
                    icon: _typeIcon(inv.type),
                    color: _typeColor(inv.type),
                    size: 40,
                    iconSize: 21,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${inv.name} (${inv.symbol})',
                            style: const TextStyle(
                                fontWeight: FontWeight.w600)),
                        Text(
                          '${_number.format(inv.quantity)}$unitLabel × '
                          '${_format.format(inv.currentPrice ?? inv.buyPrice)}',
                          style: TextStyle(
                              fontSize: 12, color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(_money(inv.currentValue ?? inv.costBasis),
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      if (pnl != null)
                        Text(
                          _hidden
                              ? '••••'
                              : '${isPositive ? '+' : ''}${_format.format(pnl)} (${pnlPercent?.toStringAsFixed(1) ?? '0'}%)',
                          style: TextStyle(
                              fontSize: 12,
                              color: isPositive ? Colors.green : Colors.red),
                        ),
                    ],
                  ),
                ],
              ),
              if (goal != null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.flag_outlined,
                        size: 14, color: Colors.blueGrey.shade400),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        'Hedef: ${goal.name}',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 11, color: Colors.blueGrey.shade600),
                      ),
                    ),
                    Text(
                      '%${((inv.currentValue ?? inv.costBasis) / goal.targetAmount * 100).clamp(0, 100).toStringAsFixed(0)}',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.blueGrey.shade600),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: goal.targetAmount > 0
                        ? ((inv.currentValue ?? inv.costBasis) /
                                goal.targetAmount)
                            .clamp(0.0, 1.0)
                            .toDouble()
                        : 0,
                    minHeight: 5,
                    backgroundColor: Colors.blueGrey.withValues(alpha: 0.12),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _typeLabel(InvestmentType type) {
    switch (type) {
      case InvestmentType.crypto:
        return 'Kripto';
      case InvestmentType.stock:
        return 'Hisse';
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

  Color _typeColor(InvestmentType type) {
    switch (type) {
      case InvestmentType.crypto:
        return Colors.orange;
      case InvestmentType.stock:
        return Colors.blue;
      case InvestmentType.gold:
        return Colors.amber;
      case InvestmentType.silver:
        return const Color(0xFF9E9E9E);
      case InvestmentType.platinum:
        return const Color(0xFF607D8B);
      case InvestmentType.palladium:
        return const Color(0xFF455A64);
      case InvestmentType.fund:
        return Colors.purple;
      case InvestmentType.etf:
        return Colors.teal;
    }
  }

  IconData _typeIcon(InvestmentType type) {
    switch (type) {
      case InvestmentType.crypto:
        return Icons.currency_bitcoin_rounded;
      case InvestmentType.stock:
        return Icons.show_chart_rounded;
      case InvestmentType.gold:
        return Icons.workspace_premium_rounded;
      case InvestmentType.silver:
        return Icons.monetization_on_rounded;
      case InvestmentType.platinum:
        return Icons.diamond_rounded;
      case InvestmentType.palladium:
        return Icons.science_rounded;
      case InvestmentType.fund:
        return Icons.account_balance_rounded;
      case InvestmentType.etf:
        return Icons.pie_chart_rounded;
    }
  }

  Future<void> _addInvestment() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const AddInvestmentScreen()),
    );
    _load();
  }
}
