// ignore_for_file: use_build_context_synchronously
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../models/vehicle.dart';
import '../services/vehicle_service.dart';

class AddVehicleScreen extends StatefulWidget {
  final Vehicle? existing;

  const AddVehicleScreen({super.key, this.existing});

  @override
  State<AddVehicleScreen> createState() => _AddVehicleScreenState();
}

class _AddVehicleScreenState extends State<AddVehicleScreen> {
  final _formKey = GlobalKey<FormState>();
  final _service = VehicleService();
  final _picker = ImagePicker();

  final _pageController = PageController();
  int _currentStep = 0;

  late final TextEditingController _plateCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _brandCtrl;
  late final TextEditingController _modelCtrl;
  late final TextEditingController _yearCtrl;
  late final TextEditingController _mileageCtrl;

  FuelType _fuelType = FuelType.gasoline;
  FuelUnit _fuelUnit = FuelUnit.liter;
  bool _showInGeneralTransactions = true;
  String? _photoBase64;

  DateTime? _inspectionDate;
  DateTime? _kaskoDate;
  DateTime? _trafficInsuranceDate;
  DateTime? _mtvFirstDate;
  DateTime? _mtvSecondDate;

  bool _saving = false;
  bool _remindersExpanded = false;
  String? _plateError;

  static const _primaryColor = Color(0xFF6C63FF);
  static const _sectionTitleStyle = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w700,
    color: _primaryColor,
    letterSpacing: 0.5,
  );

  @override
  void initState() {
    super.initState();
    final v = widget.existing;
    _plateCtrl = TextEditingController(text: v?.plate ?? '');
    _nameCtrl = TextEditingController(text: v?.name ?? '');
    _brandCtrl = TextEditingController(text: v?.brand ?? '');
    _modelCtrl = TextEditingController(text: v?.model ?? '');
    _yearCtrl = TextEditingController(
      text: v?.year != null ? v!.year.toString() : '',
    );
    _mileageCtrl = TextEditingController(
      text: v != null ? v.initialMileage.toStringAsFixed(0) : '',
    );
    _fuelType = v?.fuelType ?? FuelType.gasoline;
    _fuelUnit = v?.fuelUnit ?? FuelUnit.liter;
    _showInGeneralTransactions = v?.showInGeneralTransactions ?? true;
    _photoBase64 = v?.photoBase64;
    _inspectionDate = v?.inspectionDate;
    _kaskoDate = v?.kaskoDate;
    _trafficInsuranceDate = v?.trafficInsuranceDate;
    _mtvFirstDate = v?.mtvFirstInstallmentDate;
    _mtvSecondDate = v?.mtvSecondInstallmentDate;
    _remindersExpanded = v != null &&
        (v.inspectionDate != null ||
            v.kaskoDate != null ||
            v.trafficInsuranceDate != null ||
            v.mtvFirstInstallmentDate != null ||
            v.mtvSecondInstallmentDate != null);
  }

  @override
  void dispose() {
    _plateCtrl.dispose();
    _nameCtrl.dispose();
    _brandCtrl.dispose();
    _modelCtrl.dispose();
    _yearCtrl.dispose();
    _mileageCtrl.dispose();
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Kamera'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Galeri'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 80,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (mounted) {
        setState(() {
          _photoBase64 = base64Encode(bytes);
        });
      }
    } catch (e) {
      debugPrint('Fotoğraf seçilemedi: $e');
    }
  }

  Future<void> _selectDate(
    DateTime? initial,
    ValueChanged<DateTime?> onPicked,
  ) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial ?? now,
      firstDate: DateTime(now.year - 20),
      lastDate: DateTime(now.year + 20),
    );
    if (picked != null) {
      onPicked(picked);
    }
  }

  String _dateText(DateTime? date) {
    if (date == null) return 'Seçiniz...';
    return DateFormat('dd.MM.yyyy').format(date);
  }

  InputDecoration _inputDecoration(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: const Color(0xFFF8F9FA),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _primaryColor, width: 1.5),
      ),
    );
  }

  Widget _sectionCard({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: _primaryColor),
              const SizedBox(width: 8),
              Text(title, style: _sectionTitleStyle),
            ],
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _buildPhotoPicker() {
    return Center(
      child: GestureDetector(
        onTap: _pickImage,
        child: Container(
          width: 110,
          height: 110,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFFF5F6F8),
            border: Border.all(color: const Color(0xFFE0E0E0), width: 1.5),
          ),
          child: ClipOval(
            child: _photoBase64 != null
                ? Image.memory(
                    base64Decode(_photoBase64!),
                    fit: BoxFit.cover,
                    width: 110,
                    height: 110,
                  )
                : const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.directions_car,
                        size: 36,
                        color: Color(0xFFFF5252),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Fotoğraf Ekle',
                        style: TextStyle(
                          fontSize: 11,
                          color: Color(0xFF8E8E93),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildPlateField() {
    return TextFormField(
      controller: _plateCtrl,
      textCapitalization: TextCapitalization.characters,
      textInputAction: TextInputAction.next,
      onChanged: (value) {
        final upper = value.toUpperCase();
        if (upper != value) {
          _plateCtrl.value = _plateCtrl.value.copyWith(
            text: upper,
            selection: TextSelection.collapsed(offset: upper.length),
          );
        }
        if (_plateError != null) {
          setState(() => _plateError = null);
        }
      },
      decoration: _inputDecoration('Plaka').copyWith(
        prefixIcon: Container(
          margin: const EdgeInsets.only(right: 8),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: const BoxDecoration(
            color: _primaryColor,
            borderRadius: BorderRadius.horizontal(left: Radius.circular(14)),
          ),
          child: const Text(
            'TR',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        hintText: '34 ABC 123',
      ),
      validator: (v) {
        if (v == null || v.trim().isEmpty) {
          return 'Plaka zorunludur';
        }
        if (_plateError != null) return _plateError;
        return null;
      },
    );
  }

  Widget _buildStepIndicator() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _currentStep == 0 ? '1/2 · Temel Bilgiler' : '2/2 · Yakıt / Enerji Türü',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1C1C1E),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: _primaryColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: _currentStep >= 1 ? _primaryColor : const Color(0xFFE5E5EA),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStep1() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildPhotoPicker(),
            const SizedBox(height: 20),
            _sectionCard(
              title: 'TEMEL BİLGİLER',
              icon: Icons.directions_car,
              children: [
                _buildPlateField(),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _nameCtrl,
                  textInputAction: TextInputAction.next,
                  decoration: _inputDecoration(
                    'Araç Adı / Takma Ad',
                    hint: 'Örn: Siyah Passat, İş Arabası',
                  ),
                ),
              ],
            ),
            _sectionCard(
              title: 'ARAÇ BİLGİLERİ',
              icon: Icons.directions_car,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _brandCtrl,
                        textInputAction: TextInputAction.next,
                        decoration: _inputDecoration('Marka', hint: 'Volkswagen'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _modelCtrl,
                        textInputAction: TextInputAction.next,
                        decoration: _inputDecoration('Model', hint: 'Golf 8'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _yearCtrl,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.next,
                        maxLength: 4,
                        buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                        decoration: _inputDecoration('Yıl', hint: '2024'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _mileageCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        textInputAction: TextInputAction.done,
                        decoration: _inputDecoration('Kilometre (km)', hint: '0'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFuelTypeButton(FuelType type) {
    final selected = _fuelType == type;
    IconData icon;
    switch (type) {
      case FuelType.gasoline:
        icon = Icons.local_gas_station;
      case FuelType.diesel:
        icon = Icons.local_gas_station;
      case FuelType.lpg:
        icon = Icons.propane_tank_outlined;
      case FuelType.hybrid:
        icon = Icons.electric_car;
      case FuelType.electric:
        icon = Icons.bolt;
    }

    return GestureDetector(
      onTap: () => setState(() => _fuelType = type),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? _primaryColor : const Color(0xFFF8F9FA),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? _primaryColor : const Color(0xFFE0E0E0),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: selected ? Colors.white : const Color(0xFF8E8E93)),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                type.labelTr,
                style: TextStyle(
                  color: selected ? Colors.white : const Color(0xFF1C1C1E),
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFuelUnitButton(FuelUnit unit) {
    final selected = _fuelUnit == unit;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _fuelUnit = unit),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? _primaryColor : const Color(0xFFF8F9FA),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? _primaryColor : const Color(0xFFE0E0E0),
            ),
          ),
          child: Text(
            unit.labelTr,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? Colors.white : const Color(0xFF1C1C1E),
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDateField(String label, DateTime? value, ValueChanged<DateTime?> onChanged) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 6),
          GestureDetector(
            onTap: () => _selectDate(value, onChanged),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8F9FA),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                _dateText(value),
                style: TextStyle(
                  fontSize: 15,
                  color: value != null ? const Color(0xFF1C1C1E) : const Color(0xFF8E8E93),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep2() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionCard(
            title: 'YAKIT / ENERJİ TÜRÜ',
            icon: Icons.bolt,
            children: [
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 3.0,
                children: FuelType.values.map(_buildFuelTypeButton).toList(),
              ),
              const SizedBox(height: 20),
              const Text(
                'Yakıt Birimi',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _buildFuelUnitButton(FuelUnit.liter),
                  const SizedBox(width: 12),
                  _buildFuelUnitButton(FuelUnit.gallon),
                ],
              ),
            ],
          ),
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                const Icon(Icons.bar_chart, size: 20, color: _primaryColor),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Araç giderlerini genel işlemler listesinde göster',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        'Yakıt, bakım ve diğer giderler ana sayfada listelenir',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade500,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: _showInGeneralTransactions,
                  onChanged: (v) => setState(() => _showInGeneralTransactions = v),
                  activeThumbColor: _primaryColor,
                ),
              ],
            ),
          ),
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F1F5),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                initiallyExpanded: _remindersExpanded,
                onExpansionChanged: (v) => setState(() => _remindersExpanded = v),
                title: const Text(
                  'Hatırlatıcılar & Resmi Tarihler',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1C1C1E),
                  ),
                ),
                trailing: Icon(
                  _remindersExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                  color: const Color(0xFF8E8E93),
                ),
                children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    margin: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.notifications_active, size: 16, color: _primaryColor),
                            const SizedBox(width: 8),
                            const Text(
                              'HATIRLATICILAR & RESMİ TARİHLER',
                              style: _sectionTitleStyle,
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _buildDateField(
                          'Muayene geçerlilik tarihi',
                          _inspectionDate,
                          (d) => setState(() => _inspectionDate = d),
                        ),
                        _buildDateField(
                          'Kasko geçerlilik tarihi',
                          _kaskoDate,
                          (d) => setState(() => _kaskoDate = d),
                        ),
                        _buildDateField(
                          'Trafik sigortası geçerlilik tarihi',
                          _trafficInsuranceDate,
                          (d) => setState(() => _trafficInsuranceDate = d),
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: _buildDateField(
                                'MTV 1. Taksit (Ocak)',
                                _mtvFirstDate,
                                (d) => setState(() => _mtvFirstDate = d),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildDateField(
                                'MTV 2. Taksit (Temmuz)',
                                _mtvSecondDate,
                                (d) => setState(() => _mtvSecondDate = d),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _nextStep() {
    if (_currentStep == 0) {
      if (!_formKey.currentState!.validate()) return;
    }
    _pageController.nextPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  void _previousStep() {
    _pageController.previousPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final plate = _plateCtrl.text.trim().toUpperCase();
    final duplicate = await _service.isPlateTaken(
      plate,
      excludeId: widget.existing?.id,
    );
    if (!mounted) return;
    if (duplicate) {
      setState(() => _plateError = 'Bu plaka zaten kayıtlı');
      _formKey.currentState!.validate();
      return;
    }

    setState(() => _saving = true);

    final mileage = double.tryParse(
          _mileageCtrl.text.trim().replaceAll('.', '').replaceAll(',', '.'),
        ) ??
        0;
    final year = int.tryParse(_yearCtrl.text.trim());

    final vehicle = Vehicle(
      id: widget.existing?.id ?? const Uuid().v4(),
      name: _nameCtrl.text.trim().isEmpty
          ? (plate.isEmpty ? 'Araç' : plate)
          : _nameCtrl.text.trim(),
      brand: _brandCtrl.text.trim().isEmpty ? null : _brandCtrl.text.trim(),
      model: _modelCtrl.text.trim().isEmpty ? null : _modelCtrl.text.trim(),
      plate: plate.isEmpty ? null : plate,
      year: year,
      fuelType: _fuelType,
      fuelUnit: _fuelUnit,
      initialMileage: mileage,
      photoBase64: _photoBase64,
      showInGeneralTransactions: _showInGeneralTransactions,
      inspectionDate: _inspectionDate,
      kaskoDate: _kaskoDate,
      trafficInsuranceDate: _trafficInsuranceDate,
      mtvFirstInstallmentDate: _mtvFirstDate,
      mtvSecondInstallmentDate: _mtvSecondDate,
    );

    await _service.saveVehicle(vehicle);
    if (!mounted) return;
    Navigator.pop(context, vehicle);
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existing != null;
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF8F9FA),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF1C1C1E)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          isEditing ? 'Araç Düzenle' : 'Araç Ekle',
          style: const TextStyle(
            color: Color(0xFF1C1C1E),
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          _buildStepIndicator(),
          Expanded(
            child: PageView(
              controller: _pageController,
              physics: const NeverScrollableScrollPhysics(),
              onPageChanged: (index) => setState(() => _currentStep = index),
              children: [
                _buildStep1(),
                _buildStep2(),
              ],
            ),
          ),
          Container(
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
              MediaQuery.paddingOf(context).bottom + 16,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 12,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: Row(
              children: [
                if (_currentStep > 0)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _previousStep,
                      icon: const Icon(Icons.arrow_back, size: 18),
                      label: const Text('Geri'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF1C1C1E),
                        side: const BorderSide(color: Color(0xFFE0E0E0)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  )
                else
                  const Spacer(),
                if (_currentStep > 0) const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _saving ? null : (_currentStep == 0 ? _nextStep : _save),
                    icon: _currentStep == 0
                        ? const Icon(Icons.arrow_forward, size: 18)
                        : const Icon(Icons.check, size: 18),
                    label: Text(
                      _saving
                          ? 'Kaydediliyor...'
                          : (_currentStep == 0 ? 'Devam' : 'Kaydet'),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryColor,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: _primaryColor.withValues(alpha: 0.5),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
