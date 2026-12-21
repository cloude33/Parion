import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../models/vehicle.dart';
import '../services/vehicle_service.dart';

class AddVehicleLogScreen extends StatefulWidget {
  final Vehicle vehicle;

  const AddVehicleLogScreen({super.key, required this.vehicle});

  @override
  State<AddVehicleLogScreen> createState() => _AddVehicleLogScreenState();
}

class _AddVehicleLogScreenState extends State<AddVehicleLogScreen> {
  final _formKey = GlobalKey<FormState>();
  final _service = VehicleService();

  final _mileageCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _litersCtrl = TextEditingController();
  final _descCtrl = TextEditingController();

  VehicleLogType _type = VehicleLogType.fuel;
  DateTime _date = DateTime.now();
  bool _saving = false;

  static final _dateFormat = DateFormat('dd.MM.yyyy');

  @override
  void dispose() {
    _mileageCtrl.dispose();
    _amountCtrl.dispose();
    _litersCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  bool get _isFuel => _type == VehicleLogType.fuel;

  double? _parse(String s) =>
      double.tryParse(s.trim().replaceAll('.', '').replaceAll(',', '.'));

  InputDecoration _dec(String label, {String? hint}) => InputDecoration(
        labelText: label,
        hintText: hint,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      );

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final liters = _isFuel ? _parse(_litersCtrl.text) : null;
    final amount = _parse(_amountCtrl.text) ?? 0;
    final log = VehicleLog(
      id: const Uuid().v4(),
      vehicleId: widget.vehicle.id,
      type: _type,
      mileage: _parse(_mileageCtrl.text) ?? 0,
      amount: amount,
      liters: liters,
      pricePerLiter: (_isFuel && liters != null && liters > 0)
          ? amount / liters
          : null,
      description:
          _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
      date: _date,
    );
    await _service.saveLog(log);
    if (!mounted) return;
    Navigator.pop(context, log);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kayıt Ekle')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            DropdownButtonFormField<VehicleLogType>(
              initialValue: _type,
              decoration: _dec('Kayıt Türü'),
              items: VehicleLogType.values
                  .map((t) =>
                      DropdownMenuItem(value: t, child: Text(t.labelTr)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _type = v);
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _mileageCtrl,
              decoration: _dec('Kilometre (km)', hint: 'örn. 45230'),
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              validator: (v) =>
                  (v == null || _parse(v) == null) ? 'Zorunlu' : null,
            ),
            const SizedBox(height: 12),
            if (_isFuel) ...[
              TextFormField(
                controller: _litersCtrl,
                decoration: _dec('Alınan Yakıt (litre)', hint: 'örn. 32,5'),
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                validator: (v) =>
                    (v == null || _parse(v) == null) ? 'Zorunlu' : null,
              ),
              const SizedBox(height: 12),
            ],
            TextFormField(
              controller: _amountCtrl,
              decoration: _dec('Toplam Tutar (₺)'),
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              validator: (v) =>
                  (v == null || _parse(v) == null) ? 'Zorunlu' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descCtrl,
              decoration: _dec(
                _type == VehicleLogType.maintenance
                    ? 'Bakım Açıklaması'
                    : 'Açıklama (isteğe bağlı)',
                hint: _type == VehicleLogType.maintenance
                    ? 'örn. Yağ değişimi'
                    : null,
              ),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Tarih'),
              subtitle: Text(_dateFormat.format(_date)),
              trailing: const Icon(Icons.calendar_today),
              onTap: _pickDate,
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
