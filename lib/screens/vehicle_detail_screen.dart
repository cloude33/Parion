import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/vehicle.dart';
import '../services/vehicle_service.dart';
import 'add_vehicle_log_screen.dart';
import 'add_vehicle_screen.dart';
import '../widgets/common/responsive_action_button.dart';

class VehicleDetailScreen extends StatefulWidget {
  final Vehicle vehicle;

  const VehicleDetailScreen({super.key, required this.vehicle});

  @override
  State<VehicleDetailScreen> createState() => _VehicleDetailScreenState();
}

class _VehicleDetailScreenState extends State<VehicleDetailScreen> {
  final _service = VehicleService();
  late Vehicle _vehicle;
  List<VehicleLog> _logs = [];
  VehicleStats? _stats;
  bool _loading = true;

  static final _money = NumberFormat.currency(locale: 'tr_TR', symbol: '₺');
  static final _km = NumberFormat('#,##0', 'tr_TR');
  static final _dateFormat = DateFormat('dd.MM.yyyy');

  @override
  void initState() {
    super.initState();
    _vehicle = widget.vehicle;
    _load();
  }

  Future<void> _load() async {
    final logs = await _service.getLogs(_vehicle.id);
    final stats = VehicleStats.compute(_vehicle, logs);
    if (!mounted) return;
    setState(() {
      _logs = logs;
      _stats = stats;
      _loading = false;
    });
  }

  Future<void> _addLog() async {
    final result = await Navigator.push<VehicleLog>(
      context,
      MaterialPageRoute(
        builder: (_) => AddVehicleLogScreen(vehicle: _vehicle),
      ),
    );
    if (result != null) _load();
  }

  Future<void> _editVehicle() async {
    final result = await Navigator.push<Vehicle>(
      context,
      MaterialPageRoute(builder: (_) => AddVehicleScreen(existing: _vehicle)),
    );
    if (result != null) {
      setState(() => _vehicle = result);
      _load();
    }
  }

  Future<void> _deleteLog(VehicleLog log) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kayıt silinsin mi?'),
        content: Text('${log.type.labelTr} kaydı silinecek.'),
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
      await _service.deleteLog(log.id);
      _load();
    }
  }

  IconData _iconFor(VehicleLogType type) => switch (type) {
        VehicleLogType.fuel => Icons.local_gas_station,
        VehicleLogType.maintenance => Icons.build,
        VehicleLogType.other => Icons.receipt_long,
      };

  Widget _stat(String label, String value) => Expanded(
        child: Column(
          children: [
            Text(value,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(label,
                style: const TextStyle(fontSize: 12, color: Colors.grey)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final stats = _stats;
    return Scaffold(
      appBar: AppBar(
        title: Text(_vehicle.plate ?? _vehicle.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            tooltip: 'Araç bilgilerini düzenle',
            onPressed: _editVehicle,
          ),
        ],
      ),
      bottomNavigationBar: ResponsiveActionButton(
        icon: Icons.add,
        label: 'Kayıt Ekle',
        onPressed: _addLog,
        background: const Color(0xFF00897B),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                if (_vehicle.brand != null || _vehicle.model != null || _vehicle.year != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      [
                        if (_vehicle.brand != null) _vehicle.brand!,
                        if (_vehicle.model != null) _vehicle.model!,
                        if (_vehicle.year != null) _vehicle.year.toString(),
                      ].join(' · '),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF8E8E93),
                      ),
                    ),
                  ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 16),
                    child: Row(
                      children: [
                        _stat(
                          'Güncel KM',
                          '${_km.format(stats?.currentMileage ?? _vehicle.initialMileage)} km',
                        ),
                        _stat(
                          'Yakıt Masrafı',
                          _money.format(stats?.totalFuelCost ?? 0),
                        ),
                        _stat(
                          'Tüketim (L/100km)',
                          stats?.avgConsumptionPer100Km != null
                              ? stats!.avgConsumptionPer100Km!
                                  .toStringAsFixed(1)
                                  .replaceAll('.', ',')
                              : '-',
                        ),
                      ],
                    ),
                  ),
                ),
                if (stats != null && stats.totalMaintenanceCost > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Bakım masrafı: ${_money.format(stats.totalMaintenanceCost)} · Toplam: ${_money.format(stats.totalCost)}',
                      style: const TextStyle(color: Colors.grey),
                    ),
                  ),
                const SizedBox(height: 16),
                if (_logs.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Henüz kayıt yok.\nYakıt dolumu veya bakım kaydı ekleyin.',
                      textAlign: TextAlign.center,
                    ),
                  )
                else
                  ..._logs.map(
                    (log) => Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: CircleAvatar(
                          child: Icon(_iconFor(log.type), size: 20),
                        ),
                        title: Text(
                          log.description?.isNotEmpty == true
                              ? log.description!
                              : log.type.labelTr,
                        ),
                        subtitle: Text([
                          _dateFormat.format(log.date),
                          '${_km.format(log.mileage)} km',
                          if (log.liters != null)
                            '${log.liters!.toStringAsFixed(1).replaceAll('.', ',')} L',
                          if (log.pricePerLiter != null)
                            '${_money.format(log.pricePerLiter!)}/L',
                        ].join(' · ')),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _money.format(log.amount),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _deleteLog(log),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
