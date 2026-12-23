import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../models/goal.dart';
import '../models/investment.dart';
import '../services/data_service.dart';
import '../services/investment_service.dart';

class AddInvestmentScreen extends StatefulWidget {
  final Investment? existing;
  const AddInvestmentScreen({super.key, this.existing});

  @override
  State<AddInvestmentScreen> createState() => _AddInvestmentScreenState();
}

class _AddInvestmentScreenState extends State<AddInvestmentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _service = InvestmentService();
  final _symbolCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _quantityCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  InvestmentType _type = InvestmentType.crypto;
  InvestmentCurrency _currency = InvestmentCurrency.try_;
  InvestmentUnit _unit = InvestmentUnit.adet;
  String? _goalId;
  List<Goal> _goals = [];
  DateTime _buyDate = DateTime.now();
  bool _loading = false;
  bool _fetchingPrice = false;
  List<Map<String, String>> _cryptoCoins = [];
  bool _loadingCoins = false;

  @override
  void initState() {
    super.initState();
    if (widget.existing != null) {
      final e = widget.existing!;
      _type = e.type;
      _symbolCtrl.text = e.symbol;
      _nameCtrl.text = e.name;
      _quantityCtrl.text = e.quantity.toString();
      _priceCtrl.text = e.buyPrice.toStringAsFixed(2);
      _notesCtrl.text = e.notes ?? '';
      _currency = e.currency;
      _buyDate = e.buyDate;
      _unit = e.unit;
      _goalId = e.goalId;
    } else if (_type.isMetal) {
      _unit = InvestmentUnit.gram;
    }
    _loadGoals();
  }

  Future<void> _loadGoals() async {
    try {
      final goals = await DataService().getGoals();
      if (mounted) setState(() => _goals = goals);
    } catch (e) {
      debugPrint('AddInvestment: hedefler yüklenemedi: $e');
    }
  }

  @override
  void dispose() {
    _symbolCtrl.dispose();
    _nameCtrl.dispose();
    _quantityCtrl.dispose();
    _priceCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCoins() async {
    if (_cryptoCoins.isNotEmpty) return;
    setState(() => _loadingCoins = true);
    final coins = await _service.fetchTopCryptos();
    if (mounted) setState(() { _cryptoCoins = coins; _loadingCoins = false; });
  }

  /// Metal türünde sembol/ad kullanıcıdan istenmez; tür ve birimden türetilir.
  String get _derivedSymbol => switch (_type) {
        InvestmentType.gold => _unit.name.toUpperCase(),
        InvestmentType.silver => 'GUMUS',
        InvestmentType.platinum => 'PLATIN',
        InvestmentType.palladium => 'PALADYUM',
        _ => '',
      };

  String get _derivedName => switch (_type) {
        InvestmentType.gold => _unit == InvestmentUnit.bilezik22
            ? '22 Ayar Bilezik'
            : '${_unit.labelTr} Altın',
        _ => _metalName(_type),
      };

  /// Girilen tür/sembol için güncel fiyatı çekip Alış Fiyatı alanına yazar.
  /// Kullanıcı değeri daha sonra elle değiştirebilir.
  Future<void> _fetchCurrentPrice({bool silent = false}) async {
    final symbol = _type.isMetal ? _derivedSymbol : _symbolCtrl.text.trim();
    if (symbol.isEmpty) {
      if (!silent) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Önce sembol girin')),
        );
      }
      return;
    }
    setState(() => _fetchingPrice = true);
    final probe = Investment(
      id: 'temp',
      type: _type,
      symbol: symbol,
      name: _type.isMetal ? _derivedName : _nameCtrl.text.trim(),
      quantity: 1,
      buyPrice: 0,
      unit: _unit,
    );
    final price = await _service.fetchPrice(probe);
    if (!mounted) return;
    setState(() {
      _fetchingPrice = false;
      if (price > 0) _priceCtrl.text = price.toStringAsFixed(2);
    });
    if (price <= 0 && mounted && !silent) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Güncel fiyat alınamadı')),
      );
    }
  }

  /// Tür/birim değişince (yalnızca yeni yatırımda) fiyatı sessizce tazeler.
  /// Fiyatlar TL cinsinden geldiği için TL dışı para biriminde dokunulmaz.
  Future<void> _autoFetchPrice() async {
    if (widget.existing != null) return;
    if (_currency != InvestmentCurrency.try_) return;
    await _fetchCurrentPrice(silent: true);
  }

  String _metalName(InvestmentType type) {
    switch (type) {
      case InvestmentType.gold:
        return 'Altın';
      case InvestmentType.silver:
        return 'Gümüş';
      case InvestmentType.platinum:
        return 'Platin';
      case InvestmentType.palladium:
        return 'Paladyum';
      default:
        return '';
    }
  }

  Future<void> _showCoinPicker() async {
    // Liste hazır olmadan çekmeceyi açmıyoruz; aksi halde çekmece içindeki
    // yükleme göstergesi, liste gelince yenilenemediği için takılı kalıyordu.
    await _loadCoins();
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        final searchCtrl = TextEditingController();
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final filtered = searchCtrl.text.isEmpty
                ? _cryptoCoins
                : _cryptoCoins.where((c) =>
                    c['symbol']!.toLowerCase().contains(searchCtrl.text.toLowerCase()) ||
                    c['name']!.toLowerCase().contains(searchCtrl.text.toLowerCase())).toList();

            return Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
              child: SizedBox(
                height: 500,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: TextField(
                        controller: searchCtrl,
                        decoration: InputDecoration(
                          hintText: 'Kripto ara...',
                          prefixIcon: const Icon(Icons.search),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onChanged: (_) => setSheetState(() {}),
                      ),
                    ),
                    Expanded(
                      child: _loadingCoins
                          ? const Center(child: CircularProgressIndicator())
                          : filtered.isEmpty
                              ? const Center(child: Text('Kripto bulunamadı'))
                              : ListView.separated(
                                  itemCount: filtered.length,
                                  separatorBuilder: (_, _) => const Divider(height: 1),
                                  itemBuilder: (_, i) {
                                    final coin = filtered[i];
                                    return ListTile(
                                      leading: _CoinLogo(
                                        imageUrl: coin['image'],
                                        symbol: coin['symbol']!,
                                      ),
                                      title: Text(coin['name']!, style: const TextStyle(fontWeight: FontWeight.w600)),
                                      subtitle: Text('${coin['symbol']}  •  ₺${coin['current_price']}'),
                                      onTap: () {
                                        _symbolCtrl.text = coin['symbol']!;
                                        _nameCtrl.text = coin['name']!;
                                        // O anki fiyatı alış fiyatına yaz;
                                        // kullanıcı isterse değiştirebilir.
                                        final current =
                                            coin['current_price'] ?? '';
                                        if (current.isNotEmpty) {
                                          _priceCtrl.text = current;
                                        }
                                        Navigator.pop(ctx);
                                        setState(() {});
                                      },
                                    );
                                  },
                                ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);

    final quantity =
        double.tryParse(_quantityCtrl.text.replaceAll(',', '.')) ?? 0;
    final price = double.tryParse(_priceCtrl.text.replaceAll(',', '.')) ?? 0;
    final inv = Investment(
      id: widget.existing?.id ?? const Uuid().v4(),
      type: _type,
      symbol: _type.isMetal
          ? _derivedSymbol
          : _symbolCtrl.text.trim().toUpperCase(),
      name: _type.isMetal ? _derivedName : _nameCtrl.text.trim(),
      quantity: quantity,
      buyPrice: price,
      currency: _currency,
      buyDate: _buyDate,
      notes: _notesCtrl.text.trim(),
      unit: _unit,
      goalId: _goalId,
    );

    if (widget.existing != null) {
      await _service.update(inv);
    } else {
      await _service.add(inv);
      // İlk alım işlem geçmişine kaydedilir.
      await _service.addTransaction(InvestmentTransaction(
        id: const Uuid().v4(),
        investmentId: inv.id,
        name: inv.name,
        symbol: inv.symbol,
        type: InvestmentTxType.buy,
        quantity: quantity,
        price: price,
        date: _buyDate,
      ));
    }

    if (mounted) {
      setState(() => _loading = false);
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd.MM.yyyy');

    return Scaffold(
      appBar: AppBar(title: Text(widget.existing != null ? 'Yatırım Düzenle' : 'Yatırım Ekle')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            DropdownButtonFormField<InvestmentType>(
              initialValue: _type,
              decoration: InputDecoration(labelText: 'Tür', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
              items: const [
                DropdownMenuItem(value: InvestmentType.crypto, child: Text('Kripto Para')),
                DropdownMenuItem(value: InvestmentType.stock, child: Text('Hisse Senedi')),
                DropdownMenuItem(value: InvestmentType.gold, child: Text('Altın')),
                DropdownMenuItem(value: InvestmentType.silver, child: Text('Gümüş')),
                DropdownMenuItem(value: InvestmentType.platinum, child: Text('Platin')),
                DropdownMenuItem(value: InvestmentType.palladium, child: Text('Paladyum')),
                DropdownMenuItem(value: InvestmentType.fund, child: Text('Fon')),
                DropdownMenuItem(value: InvestmentType.etf, child: Text('ETF')),
              ],
              onChanged: (v) {
                if (v == null) return;
                setState(() {
                  _type = v;
                  _unit = v.isMetal ? InvestmentUnit.gram : InvestmentUnit.adet;
                });
                _autoFetchPrice();
              },
            ),
            if (_type == InvestmentType.gold) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: Text('Birim Türü',
                    style: TextStyle(
                        fontWeight: FontWeight.w600, color: Colors.grey.shade700)),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: InvestmentUnit.values
                    .where((u) => u.isWeightBased)
                    .map((u) => ChoiceChip(
                          label: Text(u.labelTr),
                          selected: _unit == u,
                          onSelected: (_) {
                            setState(() => _unit = u);
                            _autoFetchPrice();
                          },
                        ))
                    .toList(),
              ),
            ],
            if (_type.isMetal) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$_derivedName · $_derivedSymbol',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(_fetchingPrice ? 'fiyat alınıyor...' : 'anlık fiyat',
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                  ],
                ),
              ),
            ] else ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _symbolCtrl,
                decoration: InputDecoration(
                  labelText: 'Sembol',
                  hintText: _type == InvestmentType.crypto ? 'BTC' : 'THYAO',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  suffixIcon: _type == InvestmentType.crypto
                      ? IconButton(icon: const Icon(Icons.search), onPressed: _showCoinPicker)
                      : null,
                ),
                onFieldSubmitted: (_) => _fetchCurrentPrice(silent: true),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Zorunlu' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: 'Ad',
                  hintText: _type == InvestmentType.crypto ? 'Bitcoin' : 'Türk Hava Yolları',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Zorunlu' : null,
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _quantityCtrl,
                    decoration: InputDecoration(
                      labelText: _type.isMetal
                          ? 'Miktar (${_unit.labelTr})'
                          : 'Miktar',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Zorunlu' : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _priceCtrl,
                    decoration: InputDecoration(
                      labelText: 'Alış Fiyatı',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      suffixIcon: _fetchingPrice
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            )
                          : IconButton(
                              icon: const Icon(Icons.refresh, size: 20),
                              tooltip: 'Güncel fiyatı getir',
                              onPressed: () => _fetchCurrentPrice(),
                            ),
                    ),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Zorunlu' : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<InvestmentCurrency>(
              initialValue: _currency,
              decoration: InputDecoration(labelText: 'Para Birimi', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
              items: const [
                DropdownMenuItem(value: InvestmentCurrency.try_, child: Text('₺ (TL)')),
                DropdownMenuItem(value: InvestmentCurrency.usd, child: Text('\$ (USD)')),
                DropdownMenuItem(value: InvestmentCurrency.eur, child: Text('€ (EUR)')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _currency = v);
              },
            ),
            if (_goals.isNotEmpty) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _goalId ?? '',
                decoration: InputDecoration(
                  labelText: 'Bağlı Hedef (isteğe bağlı)',
                  border:
                      OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                items: [
                  const DropdownMenuItem(value: '', child: Text('Hedef yok')),
                  ..._goals.map(
                    (g) => DropdownMenuItem(value: g.id, child: Text(g.name)),
                  ),
                ],
                onChanged: (v) => setState(
                  () => _goalId = (v == null || v.isEmpty) ? null : v,
                ),
              ),
            ],
            const SizedBox(height: 12),
            InkWell(
              onTap: () async {
                final date = await showDatePicker(
                  context: context,
                  initialDate: _buyDate,
                  firstDate: DateTime(2000),
                  lastDate: DateTime.now(),
                );
                if (date != null) setState(() => _buyDate = date);
              },
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Alış Tarihi',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: Text(dateFormat.format(_buyDate)),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notesCtrl,
              decoration: InputDecoration(
                labelText: 'Notlar (isteğe bağlı)',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 48,
              child: ElevatedButton(
                onPressed: _loading ? null : _save,
                child: _loading
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(widget.existing != null ? 'Güncelle' : 'Ekle'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kripto logosu; görsel yüklenemezse sembolün ilk harfine düşer.
class _CoinLogo extends StatelessWidget {
  final String? imageUrl;
  final String symbol;

  const _CoinLogo({required this.imageUrl, required this.symbol});

  @override
  Widget build(BuildContext context) {
    final fallback = CircleAvatar(
      radius: 18,
      backgroundColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.15),
      child: Text(
        symbol.isEmpty ? '?' : symbol[0].toUpperCase(),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );

    final url = imageUrl;
    if (url == null || url.isEmpty) return fallback;

    return ClipOval(
      child: Image.network(
        url,
        width: 36,
        height: 36,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
        loadingBuilder: (context, child, progress) =>
            progress == null ? child : fallback,
      ),
    );
  }
}
