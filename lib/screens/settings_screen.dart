// ignore_for_file: deprecated_member_use, use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../models/user.dart';
import '../services/data_service.dart';
import '../services/theme_service.dart';
import '../services/notification_service.dart';
import '../services/auth_service.dart';
import '../services/auth/biometric_auth_service.dart';
import '../services/app_lock_service.dart';
import '../services/pin_lock_service.dart';
import '../services/app_version_service.dart';
import '../services/language_service.dart';

import '../l10n/app_localizations.dart';
import 'currency_settings_screen.dart';
import '../utils/responsive_helper.dart';
import 'user_selection_screen.dart';
import 'debt_list_screen.dart';
import 'bill_templates_screen.dart';
import 'categories_screen.dart';
import 'help_screen.dart';
import 'about_screen.dart';
import 'manage_wallets_screen.dart';
import 'manage_loans_screen.dart';
import 'vehicles_screen.dart';
import 'warranties_screen.dart';
import 'investment_list_screen.dart';
import 'notification_settings_screen.dart';
import 'cloud_backup_screen.dart';
import 'backup_and_export_screen.dart';
import 'family/family_groups_screen.dart';

import '../widgets/common/premium_icon.dart';
import '../widgets/theme_toggle_button.dart';
import '../widgets/debug_background_lock_widget.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final DataService _dataService = DataService();

  final ThemeService _themeService = ThemeService();
  final NotificationService _notificationService = NotificationService();
  User? _currentUser;
  bool _loading = true;
  ThemeMode _currentThemeMode = ThemeMode.system;
  bool _isBiometricAvailable = false;
  String? _authMethod;
  bool _pinEnabled = false;
  String _appVersion = '';

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _checkBiometricAvailability();
    _loadAuthMethod();
    _loadPinStatus();
  }

  Future<void> _loadPinStatus() async {
    final enabled = await PinLockService().isPinEnabled();
    if (mounted) setState(() => _pinEnabled = enabled);
  }

  Future<void> _togglePin(bool value) async {
    if (!value) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('PIN kilidini kaldır'),
          content: const Text(
            'PIN kilidi kaldırılırsa uygulama herkes tarafından açılabilir. Devam edilsin mi?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Kaldır'),
            ),
          ],
        ),
      );
      if (ok != true) return;
      await PinLockService().disablePin();
      if (mounted) setState(() => _pinEnabled = false);
      return;
    }

    final pinController = TextEditingController();
    final confirmController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('PIN kodu belirle'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Uygulamayı açarken sorulacak 4 haneli PIN kodunuzu girin.',
                style: TextStyle(fontSize: 13, color: Color(0xFF8E8E93)),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: pinController,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 4,
                buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                decoration: const InputDecoration(
                  labelText: 'PIN kodu',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v == null || v.trim().length != 4)
                    ? '4 haneli PIN girin'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: confirmController,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 4,
                buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                decoration: const InputDecoration(
                  labelText: 'PIN kodu (tekrar)',
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  if (v == null || v.trim().length != 4) {
                    return '4 haneli PIN girin';
                  }
                  if (v.trim() != pinController.text.trim()) {
                    return 'PIN kodları eşleşmiyor';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(context, true);
              }
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await PinLockService().setPin(pinController.text.trim());
    pinController.dispose();
    confirmController.dispose();
    if (mounted) {
      setState(() => _pinEnabled = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PIN kilidi etkinleştirildi')),
      );
    }
  }

  Future<void> _loadAuthMethod() async {
    final method = await AuthService().getCurrentAuthMethod();
    if (mounted) {
      setState(() {
        _authMethod = method;
      });
    }
  }

  Future<void> _checkBiometricAvailability() async {
    final available = await AuthService().isBiometricAvailable();
    if (mounted) {
      setState(() {
        _isBiometricAvailable = available;
      });
    }
  }

  Future<void> _loadSettings() async {
    final themeMode = await _themeService.getThemeMode();
    final user = await _dataService.getCurrentUser();
    final version = await AppVersionService.display;
    if (mounted) {
      setState(() {
        _currentThemeMode = themeMode;
        _currentUser = user;
        _appVersion = version;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _buildSettings(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: ResponsiveHelper.getResponsivePadding(context),
      decoration: BoxDecoration(
        color: Theme.of(context).appBarTheme.backgroundColor,
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2)),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              AppLocalizations.of(context)!.settings,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).textTheme.displayLarge?.color,
              ),
            ),
          ),
          const ThemeToggleButton(),
        ],
      ),
    );
  }

  Widget _buildSettings() {
    return ListView(
      padding: ResponsiveHelper.getResponsivePadding(context),
      children: [
        _buildSection(AppLocalizations.of(context)!.generalSection, [
          _buildSettingItem(
            icon: Icons.lock_outline_rounded,
            title: 'PIN Kilidi',
            subtitle: _pinEnabled
                ? 'Uygulama PIN ile korunuyor'
                : 'Bilgilerinizi PIN ile koruyun',
            iconColor: const Color(0xFF00BFA5),
            trailing: Switch(
              value: _pinEnabled,
              onChanged: _togglePin,
              activeThumbColor: const Color(0xFF00BFA5),
            ),
            onTap: () => _togglePin(!_pinEnabled),
          ),
          _buildSettingItem(
            icon: Icons.account_balance_wallet_rounded,
            title: AppLocalizations.of(context)!.myWallets,
            subtitle: AppLocalizations.of(context)!.manageWalletsDesc,
            iconColor: Colors.blue,
            trailing: const Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: Color(0xFF8E8E93),
            ),
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const ManageWalletsScreen(),
                ),
              );
            },
          ),

          _buildSettingItem(
            icon: Icons.category_rounded,
            title: AppLocalizations.of(context)!.categories,
            subtitle: AppLocalizations.of(context)!.manageCategoriesDesc,
            iconColor: Colors.purple,
            trailing: const Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: Color(0xFF8E8E93),
            ),
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const CategoriesScreen(),
                ),
              );
            },
          ),
          _buildSettingItem(
            icon: Icons.subscriptions_rounded,
            title: 'Aboneliklerim',
            subtitle: 'Düzenli ödemeleriniz ve abonelikleriniz',
            iconColor: Colors.deepPurple,
            trailing: const Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: Color(0xFF8E8E93),
            ),
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const BillTemplatesScreen(),
                ),
              );
              _loadSettings();
            },
          ),
          _buildSettingItem(
            icon: Icons.handshake_rounded,
            title: AppLocalizations.of(context)!.debts,
            subtitle: AppLocalizations.of(context)!.trackDebtsDesc,
            iconColor: Colors.red,
            trailing: const Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: Color(0xFF8E8E93),
            ),
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const DebtListScreen()),
              );
            },
          ),
          _buildSettingItem(
            icon: Icons.diversity_3_rounded,
            title: 'Aile Paketi',
            subtitle: 'Çok kullanıcı, ortak bütçe ve borç takibi',
            iconColor: Colors.teal,
            trailing: const Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: Color(0xFF8E8E93),
            ),
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const FamilyGroupsScreen(),
                ),
              );
            },
          ),
          _buildSettingItem(
            icon: Icons.request_quote_rounded,
            title: AppLocalizations.of(context)!.loans,
            subtitle: AppLocalizations.of(context)!.manageLoansDesc,
            iconColor: Colors.indigo,
            trailing: const Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: Color(0xFF8E8E93),
            ),
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const ManageLoansScreen(),
                ),
              );
              _loadSettings();
            },
          ),
          _buildSettingItem(
            icon: Icons.candlestick_chart_rounded,
            title: 'Yatırımlarım',
            subtitle: 'Hisse, kripto, altın ve metal portföy takibi',
            iconColor: Colors.purple,
            trailing: const Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: Color(0xFF8E8E93),
            ),
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const InvestmentListScreen(),
                ),
              );
            },
          ),
          _buildSettingItem(
            icon: Icons.directions_car_filled_rounded,
            title: 'Araçlarım',
            subtitle: 'Yakıt, bakım ve kilometre takibi',
            iconColor: Colors.blueGrey,
            trailing: const Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: Color(0xFF8E8E93),
            ),
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const VehiclesScreen()),
              );
            },
          ),
          _buildSettingItem(
            icon: Icons.workspace_premium_rounded,
            title: 'Garantilerim',
            subtitle: 'Garanti bitiş takibi ve hatırlatma',
            iconColor: Colors.green,
            trailing: const Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: Color(0xFF8E8E93),
            ),
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => const WarrantiesScreen()),
              );
            },
          ),
          _buildSettingItem(
            icon: Icons.notifications_outlined,
            title: AppLocalizations.of(context)!.notifications,
            subtitle: AppLocalizations.of(context)!.notificationsDesc,
            iconColor: Colors.orange,
            trailing: const Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: Color(0xFF8E8E93),
            ),
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const NotificationSettingsScreen(),
                ),
              );
            },
          ),
          _buildSettingItem(
            icon: Icons.currency_exchange,
            title: AppLocalizations.of(context)!.currency,
            subtitle:
                '${_currentUser?.currencySymbol ?? '₺'} ${_currentUser?.currencyCode ?? 'TRY'}',
            iconColor: Colors.green,
            trailing: const Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: Color(0xFF8E8E93),
            ),
            onTap: () async {
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const CurrencySettingsScreen(),
                ),
              );
              if (result == true) {
                _loadSettings();
              }
            },
          ),
          _buildSettingItem(
            icon: Icons.language,
            title: AppLocalizations.of(context)!.language,
            subtitle: Localizations.localeOf(context).languageCode == 'tr'
                ? AppLocalizations.of(context)!.turkish
                : AppLocalizations.of(context)!.english,
            iconColor: Colors.teal,
            trailing: const Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: Color(0xFF8E8E93),
            ),
            onTap: () async {
              await _showLanguageDialog();
              setState(() {});
            },
          ),
        ]),
        const SizedBox(height: 20),
        _buildSection(AppLocalizations.of(context)!.dataSection, [
          _buildSettingItem(
            icon: Icons.cloud_outlined,
            title: AppLocalizations.of(context)!.cloudBackup,
            subtitle: AppLocalizations.of(context)!.cloudBackupDesc,
            iconColor: Colors.blueAccent,
            trailing: const Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: Color(0xFF8E8E93),
            ),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const CloudBackupScreen(),
                ),
              );
            },
          ),
          _buildSettingItem(
            icon: Icons.save_alt,
            title: AppLocalizations.of(context)!.backupAndExport,
            subtitle: AppLocalizations.of(context)!.backupAndExportDesc,
            iconColor: Colors.green,
            trailing: const Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: Color(0xFF8E8E93),
            ),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const BackupAndExportScreen(),
                ),
              );
            },
          ),
        ]),
        const SizedBox(height: 20),
        _buildSection(AppLocalizations.of(context)!.securitySection, [
          _buildSettingItem(
            icon: Icons.lock_clock,
            title: AppLocalizations.of(context)!.autoLock,
            subtitle:
                '${AppLockService().getLockTimeout()} ${AppLocalizations.of(context)!.minutes}',
            iconColor: Colors.red,
            trailing: const Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: Color(0xFF8E8E93),
            ),
            onTap: () async {
              await _showLockTimeoutDialog();
            },
          ),
          if (_isBiometricAvailable)
            _buildSettingItem(
              icon: Icons.fingerprint,
              title: AppLocalizations.of(context)!.biometricAuth,
              subtitle: AppLocalizations.of(context)!.biometricDesc,
              iconColor: Colors.blue,
              trailing: FutureBuilder<bool>(
                future: BiometricAuthServiceSingleton.instance
                    .isBiometricEnabled(),
                builder: (context, snapshot) {
                  final isEnabled = snapshot.data ?? false;
                  return Switch(
                    value: isEnabled,
                    onChanged: (value) async {
                      final biometricService =
                          BiometricAuthServiceSingleton.instance;
                      await biometricService.initialize();
                      if (value) {
                        await biometricService.enableBiometric();
                      } else {
                        await biometricService.disableBiometric();
                      }
                      setState(() {});
                    },
                  );
                },
              ),
            ),
        ]),
        const SizedBox(height: 20),
        _buildSection(AppLocalizations.of(context)!.otherSection, [
          _buildSettingItem(
            icon: Icons.help_outline,
            title: AppLocalizations.of(context)!.help,
            subtitle: AppLocalizations.of(context)!.faqDesc,
            iconColor: Colors.cyan,
            trailing: const Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: Color(0xFF8E8E93),
            ),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const HelpScreen()),
              );
            },
          ),
          _buildSettingItem(
            icon: Icons.info_outline,
            title: AppLocalizations.of(context)!.about,
            subtitle: '${AppLocalizations.of(context)!.version} $_appVersion',
            iconColor: Colors.blueGrey,
            trailing: const Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: Color(0xFF8E8E93),
            ),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const AboutScreen()),
              );
            },
          ),
        ]),
        const SizedBox(height: 20),
        _buildSection(AppLocalizations.of(context)!.dangerZone, [
          _buildSettingItem(
            icon: Icons.delete_forever,
            title: AppLocalizations.of(context)!.resetApp,
            subtitle: AppLocalizations.of(context)!.resetAppDesc,
            titleColor: const Color(0xFFFF3B30),
            onTap: _resetApp,
          ),
        ]),
        const SizedBox(height: 20),
        // Debug widget (sadece debug modda göster)
        if (kDebugMode) ...[
          _buildSection('DEBUG', [const DebugBackgroundLockWidget()]),
          const SizedBox(height: 20),
        ],
      ],
    );
  }

  Widget _buildSection(String title, List<Widget> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            title.toUpperCase(),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF8E8E93),
              letterSpacing: 0.5,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(children: items),
        ),
      ],
    );
  }

  Widget _buildSettingItem({
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? trailing,
    Color? titleColor,
    Color? iconColor,
    VoidCallback? onTap,
  }) {
    final effectiveIconColor =
        iconColor ?? titleColor ?? const Color(0xFF5E5CE6);

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      leading: PremiumIcon(icon: icon, color: effectiveIconColor),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: titleColor ?? Theme.of(context).textTheme.bodyLarge?.color,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(fontSize: 13, color: Color(0xFF8E8E93)),
      ),
      trailing: trailing,
      onTap: onTap,
    );
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _showLockTimeoutDialog() async {
    final lockService = AppLockService();
    int? selectedTimeout = lockService.getLockTimeout();

    return showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: Text(AppLocalizations.of(context)!.autoLockDuration),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RadioListTile<int>(
                    title: Text('1 ${AppLocalizations.of(context)!.minutes}'),
                    value: 1,
                    groupValue: selectedTimeout,
                    activeColor: const Color(0xFF5E5CE6),
                    onChanged: (value) {
                      setState(() => selectedTimeout = value);
                    },
                  ),
                  RadioListTile<int>(
                    title: Text('5 ${AppLocalizations.of(context)!.minutes}'),
                    value: 5,
                    groupValue: selectedTimeout,
                    activeColor: const Color(0xFF5E5CE6),
                    onChanged: (value) {
                      setState(() => selectedTimeout = value);
                    },
                  ),
                  RadioListTile<int>(
                    title: Text('10 ${AppLocalizations.of(context)!.minutes}'),
                    value: 10,
                    groupValue: selectedTimeout,
                    activeColor: const Color(0xFF5E5CE6),
                    onChanged: (value) {
                      setState(() => selectedTimeout = value);
                    },
                  ),
                  RadioListTile<int>(
                    title: Text('30 ${AppLocalizations.of(context)!.minutes}'),
                    value: 30,
                    groupValue: selectedTimeout,
                    activeColor: const Color(0xFF5E5CE6),
                    onChanged: (value) {
                      setState(() => selectedTimeout = value);
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(AppLocalizations.of(context)!.cancel),
                ),
                TextButton(
                  onPressed: () async {
                    if (selectedTimeout != null) {
                      await lockService.setLockTimeout(selectedTimeout!);
                      if (mounted) {
                        Navigator.pop(context);
                        this.setState(() {});
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              AppLocalizations.of(context)!.successMessage,
                            ),
                            backgroundColor: Colors.green,
                          ),
                        );
                      }
                    }
                  },
                  child: Text(AppLocalizations.of(context)!.save),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _resetApp() async {
    final firstConfirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context)!.resetWarningTitle),
        content: Text(AppLocalizations.of(context)!.resetWarningDesc),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(AppLocalizations.of(context)!.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              AppLocalizations.of(context)!.continueText,
              style: const TextStyle(color: Colors.orange),
            ),
          ),
        ],
      ),
    );

    if (firstConfirm != true) return;

    if (!mounted) return;
    final secondConfirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFFFF3B30),
        title: Text(
          AppLocalizations.of(context)!.resetFinalWarningTitle,
          style: const TextStyle(color: Colors.white),
        ),
        content: Text(
          AppLocalizations.of(context)!.resetFinalWarningDesc,
          style: const TextStyle(color: Colors.white),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              AppLocalizations.of(context)!.cancel,
              style: const TextStyle(color: Colors.white),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(backgroundColor: Colors.white),
            child: Text(
              AppLocalizations.of(context)!.yesReset,
              style: const TextStyle(
                color: Color(0xFFFF3B30),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );

    if (secondConfirm != true) return;

    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      await _dataService.clearAllData();

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.resetSuccess),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
        await Future.delayed(const Duration(milliseconds: 500));
        if (mounted) {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(
              builder: (context) => const UserSelectionScreen(),
            ),
            (route) => false,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Sıfırlama başarısız: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _showLanguageDialog() async {
    final languageService = LanguageService();

    await showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: ResponsiveHelper.getResponsivePadding(context),
                child: Text(
                  AppLocalizations.of(context)!.selectLanguage,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              ListTile(
                leading: const Text('🇹🇷', style: TextStyle(fontSize: 24)),
                title: const Text('Türkçe'),
                trailing: languageService.locale.languageCode == 'tr'
                    ? const Icon(Icons.check, color: Colors.blue)
                    : null,
                onTap: () async {
                  await languageService.setLocale(const Locale('tr'));
                  if (mounted) Navigator.pop(context);
                },
              ),
              ListTile(
                leading: const Text('🇺🇸', style: TextStyle(fontSize: 24)),
                title: const Text('English'),
                trailing: languageService.locale.languageCode == 'en'
                    ? const Icon(Icons.check, color: Colors.blue)
                    : null,
                onTap: () async {
                  await languageService.setLocale(const Locale('en'));
                  if (mounted) Navigator.pop(context);
                },
              ),
              const SizedBox(height: 16),
            ],
          ),
        );
      },
    );
  }
}
