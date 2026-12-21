import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/warranty_item.dart';
import '../services/warranty_service.dart';
import 'add_warranty_screen.dart';

class WarrantiesScreen extends StatefulWidget {
  const WarrantiesScreen({super.key});

  @override
  State<WarrantiesScreen> createState() => _WarrantiesScreenState();
}

class _WarrantiesScreenState extends State<WarrantiesScreen> {
  final _service = WarrantyService();
  List<WarrantyItem> _items = [];
  bool _loading = true;

  static final _dateFormat = DateFormat('dd.MM.yyyy');
  static final _money = NumberFormat.currency(locale: 'tr_TR', symbol: '₺');

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await _service.getAll();
    if (!mounted) return;
    setState(() {
      _items = items;
      _loading = false;
    });
  }

  Future<void> _add() async {
    final result = await Navigator.push<WarrantyItem>(
      context,
      MaterialPageRoute(builder: (_) => const AddWarrantyScreen()),
    );
    if (result != null) _load();
  }

  Future<void> _edit(WarrantyItem item) async {
    final result = await Navigator.push<WarrantyItem>(
      context,
      MaterialPageRoute(builder: (_) => AddWarrantyScreen(existing: item)),
    );
    if (result != null) _load();
  }

  Future<void> _delete(WarrantyItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Garanti kaydı silinsin mi?'),
        content: Text('${item.productName} silinecek, hatırlatıcılar iptal edilecek.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _service.delete(item.id);
      _load();
    }
  }

  Widget _daysChip(WarrantyItem item) {
    final days = item.daysLeft;
    final (Color color, String text) = item.isExpired
        ? (Colors.red, 'Süresi doldu')
        : days <= 30
            ? (Colors.orange, '$days gün kaldı')
            : (Colors.green, '$days gün kaldı');
    return Chip(
      label: Text(text, style: TextStyle(color: color, fontSize: 12)),
      side: BorderSide(color: color.withValues(alpha: 0.4)),
      backgroundColor: color.withValues(alpha: 0.08),
      visualDensity: VisualDensity.compact,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Garantilerim')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.add),
        label: const Text('Garanti Ekle'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Henüz garanti kaydı yok.\nÜrünleriniz için garanti bitiş tarihi ekleyin,\nbitişe 7 gün kala hatırlatalım.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _items.length,
                    itemBuilder: (context, index) {
                      final item = _items[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: item.isExpired
                                ? Colors.red.withValues(alpha: 0.15)
                                : null,
                            child: Icon(
                              Icons.verified_user_outlined,
                              color: item.isExpired ? Colors.red : null,
                            ),
                          ),
                          title: Text(item.productName),
                          subtitle: Text([
                            if (item.brand != null) item.brand!,
                            'Bitiş: ${_dateFormat.format(item.warrantyEndDate)}',
                            if (item.price != null)
                              _money.format(item.price),
                          ].join(' · ')),
                          trailing: _daysChip(item),
                          onTap: () => _edit(item),
                          onLongPress: () => _delete(item),
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
