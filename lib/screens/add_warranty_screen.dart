import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../models/warranty_item.dart';
import '../services/warranty_service.dart';

class AddWarrantyScreen extends StatefulWidget {
  final WarrantyItem? existing;

  const AddWarrantyScreen({super.key, this.existing});

  @override
  State<AddWarrantyScreen> createState() => _AddWarrantyScreenState();
}

class _AddWarrantyScreenState extends State<AddWarrantyScreen> {
  final _formKey = GlobalKey<FormState>();
  final _service = WarrantyService();

  late final TextEditingController _productCtrl;
  late final TextEditingController _brandCtrl;
  late final TextEditingController _storeCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _notesCtrl;

  DateTime _purchaseDate = DateTime.now();
  late DateTime _endDate;
  bool _saving = false;

  static final _dateFormat = DateFormat('dd.MM.yyyy');

  @override
  void initState() {
    super.initState();
    final item = widget.existing;
    _productCtrl = TextEditingController(text: item?.productName ?? '');
    _brandCtrl = TextEditingController(text: item?.brand ?? '');
    _storeCtrl = TextEditingController(text: item?.store ?? '');
    _priceCtrl = TextEditingController(
      text: item?.price != null ? item!.price!.toStringAsFixed(2) : '',
    );
    _notesCtrl = TextEditingController(text: item?.notes ?? '');
    _purchaseDate = item?.purchaseDate ?? DateTime.now();
    _endDate = item?.warrantyEndDate ??
        DateTime(_purchaseDate.year + 2, _purchaseDate.month, _purchaseDate.day);
  }

  @override
  void dispose() {
    _productCtrl.dispose();
    _brandCtrl.dispose();
    _storeCtrl.dispose();
    _priceCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  InputDecoration _dec(String label, {String? hint}) => InputDecoration(
        labelText: label,
        hintText: hint,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      );

  Future<void> _pickDate({
    required bool isPurchase,
  }) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isPurchase ? _purchaseDate : _endDate,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );
    if (picked == null) return;
    setState(() {
      if (isPurchase) {
        _purchaseDate = picked;
      } else {
        _endDate = picked;
      }
    });
  }

  void _setDurationMonths(int months) {
    setState(() {
      _endDate = DateTime(
        _purchaseDate.year,
        _purchaseDate.month + months,
        _purchaseDate.day,
      );
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_endDate.isBefore(_purchaseDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Garanti bitiş tarihi, alış tarihinden önce olamaz')),
      );
      return;
    }
    setState(() => _saving = true);
    final item = WarrantyItem(
      id: widget.existing?.id ?? const Uuid().v4(),
      productName: _productCtrl.text.trim(),
      brand: _brandCtrl.text.trim().isEmpty ? null : _brandCtrl.text.trim(),
      purchaseDate: _purchaseDate,
      warrantyEndDate: _endDate,
      store: _storeCtrl.text.trim().isEmpty ? null : _storeCtrl.text.trim(),
      notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
      price: double.tryParse(
        _priceCtrl.text.trim().replaceAll('.', '').replaceAll(',', '.'),
      ),
    );
    await _service.save(item);
    if (!mounted) return;
    Navigator.pop(context, item);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing != null ? 'Garantiyi Düzenle' : 'Garanti Ekle'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _productCtrl,
              decoration: _dec('Ürün Adı', hint: 'örn. Dizüstü Bilgisayar'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Zorunlu' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _brandCtrl,
              decoration: _dec('Marka', hint: 'örn. Lenovo'),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Alış Tarihi'),
              subtitle: Text(_dateFormat.format(_purchaseDate)),
              trailing: const Icon(Icons.calendar_today),
              onTap: () => _pickDate(isPurchase: true),
            ),
            const SizedBox(height: 8),
            const Text('Garanti Süresi',
                style: TextStyle(fontWeight: FontWeight.w500)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final months in [12, 24, 36, 60])
                  ChoiceChip(
                    label: Text('$months ay'),
                    selected: DateTime(
                          _purchaseDate.year,
                          _purchaseDate.month + months,
                          _purchaseDate.day,
                        ) ==
                        _endDate,
                    onSelected: (_) => _setDurationMonths(months),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Garanti Bitiş Tarihi'),
              subtitle: Text(_dateFormat.format(_endDate)),
              trailing: const Icon(Icons.calendar_today),
              onTap: () => _pickDate(isPurchase: false),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _storeCtrl,
              decoration: _dec('Satın Alınan Yer', hint: 'örn. Teknosa'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _priceCtrl,
              decoration: _dec('Fiyat (₺)'),
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notesCtrl,
              decoration: _dec('Notlar'),
              maxLines: 3,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Kaydediliyor...' : 'Kaydet'),
            ),
          ],
        ),
      ),
    );
  }
}
