// ignore_for_file: use_build_context_synchronously
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' hide Category;
import 'package:intl/intl.dart';
import 'dart:convert';
import 'dart:async';
import 'dart:ui';

import '../models/wallet.dart';
import '../models/transaction.dart';
import '../models/goal.dart';
import '../models/user.dart';
import '../models/category.dart';
import '../models/loan.dart';
import '../services/exchange_rate_service.dart';
import '../services/truncgil_service.dart';
import '../services/data_service.dart';
import '../services/update_check_service.dart';
import '../services/home_widget_service.dart';
import '../services/notification_service.dart';
import '../utils/currency_helper.dart';
import '../utils/responsive_helper.dart';
import '../utils/app_icons.dart';
import '../core/design/app_colors.dart';
import 'notification_history_screen.dart';
import 'add_transaction_screen.dart';
import 'add_wallet_screen.dart';
import 'edit_transaction_screen.dart';
import 'manage_goals_screen.dart';
import 'calendar_screen.dart';
import 'statistics_screen.dart';
import 'settings_screen.dart';
import '../l10n/app_localizations.dart';
import 'add_subscription_bill_screen.dart';

import '../services/credit_card_service.dart';
import '../services/transaction_filter_service.dart';
import '../models/credit_card_transaction.dart';
import '../models/credit_card.dart';
import 'edit_credit_card_transaction_screen.dart';
import 'credit_card_list_screen.dart';
import 'kmh_list_screen.dart';

import '../services/kmh_alert_service.dart';
import '../models/kmh_alert.dart';
import '../services/statement_generator_service.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../widgets/common/app_bottom_nav_bar.dart';
import '../widgets/inactivity_monitor_widget.dart';
import '../widgets/simple_auth_debug_widget.dart';
import 'exchange_rates_screen.dart';
import 'investment_list_screen.dart';
import 'ocr_scan_screen.dart';
import '../widgets/common/premium_widgets.dart';
import '../widgets/home/safe_to_spend_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _selectedIndex = 0;
  final DataService _dataService = DataService();
  final NotificationService _notificationService = NotificationService();
  final CreditCardService _creditCardService = CreditCardService();
  final KmhAlertService _kmhAlertService = KmhAlertService();

  User? _currentUser;
  List<Wallet> wallets = [];
  List<Goal> goals = [];
  List<Transaction> transactions = [];
  List<Category> _categories = [];
  List<CreditCardTransaction> _creditCardTransactions = [];
  Map<String, CreditCard> _creditCards = {};
  List<Loan> _loans = [];
  bool _loading = true;
  bool _showFabMenu = false;
  Timer? _fabMenuTimer;
  int _unreadNotificationCount = 0;
  List<KmhAlert> _kmhAlerts = [];
  final List<String> _selectedCardIds = [];
  bool _isFilterActive = false;
  double _totalCreditCardDebt = 0.0;

  late PageController _pageController;
  int _currentPage = 0;
  int _homeViewMode = 0; // 0: List, 1: Calendar
  DateTime _selectedMonth = DateTime.now();
  bool _safeToSpendExpanded = false;
  double? _usdRate;
  double? _eurRate;
  double? _goldOnsUsd;
  double? _gramAltinTl;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _pageController.addListener(() {
      final page = _pageController.page?.round() ?? 0;
      if (page != _currentPage) {
        setState(() {
          _currentPage = page;
        });
      }
    });
    WidgetsBinding.instance.addObserver(this);
    _loadData();
    HomeWidgetService().update();
    _fetchExchangeRates();
    _fetchMarketData();
    _checkForUpdate();
  }

  Future<void> _checkForUpdate() async {
    final info = await UpdateCheckService().checkForUpdate();
    if (info == null || !mounted) return;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Yeni sürüm kullanılabilir'),
        content: Text(
          'Parion ${info.latestVersion} sürümü yayınlandı. '
          'Şu anki sürümünüz: ${info.currentVersion}.\n\n'
          'Güncellemek için Google Play Store açılacak.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Sonra'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(context);
              await UpdateCheckService().openPlayStore();
            },
            child: const Text('Güncelle'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    _fabMenuTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      _loadData();
      HomeWidgetService().update();
    }
  }

  Future<void> _loadData() async {
    try {
      // Ensure preferences are initialized (web can be lax)
      await _dataService.init();

      var user = await _dataService.getCurrentUser();
      if (user == null) {
        user = User(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          name: AppLocalizations.of(context)?.userDefault ?? 'Kullanıcı',
          email: null,
          avatar: null,
          currencyCode: 'TRY',
          currencySymbol: '₺',
        );
        try {
          await _dataService.saveUser(user);
          final allUsers = await _dataService.getAllUsers();
          allUsers.add(user);
          await _dataService.saveAllUsers(allUsers);
        } catch (e) {
          debugPrint('WARN _loadData: Failed to persist initial user: $e');
        }
      }

      List<Wallet> loadedWallets = const [];
      List<Goal> loadedGoals = const [];
      List<Transaction> loadedTransactions = const [];
      List<Category> loadedCategories = const [];
      List<Loan> loadedLoans = const [];
      int unreadCount = 0;
      List<KmhAlert> kmhAlerts = const [];
      List<CreditCard> cards = const [];

      try {
        loadedWallets = await _dataService.getWallets();
      } catch (e) {
        debugPrint('WARN _loadData: wallets $e');
      }
      try {
        loadedGoals = await _dataService.getGoals();
      } catch (e) {
        debugPrint('WARN _loadData: goals $e');
      }
      try {
        loadedTransactions = await _dataService.getTransactions();
      } catch (e) {
        debugPrint('WARN _loadData: transactions $e');
      }
      try {
        final cats = await _dataService.getCategories();
        loadedCategories = List<Category>.from(cats);
      } catch (e) {
        debugPrint('WARN _loadData: categories $e');
      }
      try {
        // Update loan installment statuses before loading (marks past due as paid)
        await _dataService.updateLoanInstallmentStatuses();
        loadedLoans = await _dataService.getLoans();
      } catch (e) {
        debugPrint('WARN _loadData: loans $e');
      }
      try {
        unreadCount = await _notificationService.getUnreadCount();
      } catch (e) {
        debugPrint('WARN _loadData: notifications $e');
      }
      try {
        kmhAlerts = await _kmhAlertService.checkAllAccountsForAlerts();
      } catch (e) {
        debugPrint('WARN _loadData: kmh alerts $e');
      }
      try {
        final statementGenerator = StatementGeneratorService();
        await statementGenerator.checkAndGenerateStatements();
      } catch (e) {
        debugPrint('WARN _loadData: statement generation $e');
      }

      try {
        cards = await _creditCardService.getAllCards();
      } catch (e) {
        debugPrint('WARN _loadData: cards $e');
      }

      debugPrint('Found ${cards.length} credit cards');

      final Map<String, CreditCard> cardMap = {};
      final List<CreditCardTransaction> allCCTransactions = [];

      for (var card in cards) {
        cardMap[card.id] = card;
        try {
          final ccTransactions = await _creditCardService.getCardTransactions(
            card.id,
          );
          debugPrint(
            'Card ${card.bankName} has ${ccTransactions.length} transactions',
          );
          allCCTransactions.addAll(ccTransactions);
        } catch (e) {
          debugPrint('WARN _loadData: card tx for ${card.id} $e');
        }
      }
      debugPrint('Total CC transactions: ${allCCTransactions.length}');

      double totalCCDebt = 0.0;
      for (var card in cards) {
        try {
          final debt = await _creditCardService.getCurrentDebt(card.id);
          totalCCDebt += debt;
        } catch (e) {
          // Silently handle error
        }
      }

      if (mounted) {
        setState(() {
          _currentUser = user;
          wallets = loadedWallets;
          goals = loadedGoals;
          transactions = loadedTransactions;
          _categories = loadedCategories;
          _loans = loadedLoans;
          _unreadNotificationCount = unreadCount;
          _creditCardTransactions = allCCTransactions;
          _creditCards = cardMap;
          _kmhAlerts = kmhAlerts;
          _totalCreditCardDebt = totalCCDebt;
          _loading = false;
        });
      }
    } catch (e, st) {
      debugPrint('ERROR _loadData: $e\n$st');
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _fetchExchangeRates() async {
    try {
      final service = ExchangeRateService();
      final rates = await service.fetchRates();
      if (mounted && rates.isNotEmpty) {
        setState(() {
          _usdRate = rates.where((r) => r.code == 'USD').map((r) => 1.0 / r.rate).firstOrNull;
          _eurRate = rates.where((r) => r.code == 'EUR').map((r) => 1.0 / r.rate).firstOrNull;
        });
      }
    } catch (_) {}
  }

  Future<void> _fetchMarketData() async {
    try {
      final service = TruncgilService();
      final data = await service.fetchAll();
      if (mounted && data != null) {
        setState(() {
          _usdRate = data.usdSell();
          _eurRate = data.eurSell();
          _goldOnsUsd = data.onsUsdSell();
          _gramAltinTl = data.gramAltinSell();
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return PopScope(
      canPop: !_showFabMenu,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (_showFabMenu) {
          setState(() => _showFabMenu = false);
        }
      },
      child: GestureDetector(
        onTap: () {
          if (_showFabMenu) {
            setState(() => _showFabMenu = false);
          }
        },
        child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: _statusBarStyle,
          child: Scaffold(
            backgroundColor: Theme.of(context).scaffoldBackgroundColor,
            body: Stack(
                children: [
                  IndexedStack(
                    index: _selectedIndex,
                    children: [
                      _buildHomeContent(),
                      const CreditCardListScreen(),
                      const KmhListScreen(),
                      StatisticsScreen(
                        transactions: transactions,
                        wallets: wallets,
                        loans: _loans,
                        creditCardTransactions: _creditCardTransactions,
                      ),
                      const SettingsScreen(),
                    ],
                  ),
                  if (_showFabMenu)
                    Positioned.fill(
                      child: GestureDetector(
                        onTap: () => setState(() => _showFabMenu = false),
                        child: ClipRect(
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 5.0, sigmaY: 5.0),
                            child: Container(
                              color: Colors.black.withAlpha(85),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            bottomNavigationBar: AppBottomNavBar(
              currentIndex: _selectedIndex,
              onTap: (index) => setState(() {
                _selectedIndex = index;
                _showFabMenu = false;
              }),
            ),
            floatingActionButton: _selectedIndex == 0 ? _buildFabMenu() : null,
            floatingActionButtonLocation:
                FloatingActionButtonLocation.endFloat,
          ),
        ),
      ),
    );
  }


  /// Aktif sekmeye göre durum çubuğu stili. Ana sekmede üst alan koyu yeşil
  /// başlıkla kaplı olduğu için ikonlar açık renk kalır.
  SystemUiOverlayStyle get _statusBarStyle {
    if (_selectedIndex == 0) {
      return const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      );
    }
    return const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
    );
  }

  /// Durum çubuğu dahil ekranın üstünü kenardan kenara dolduran başlık bloğu.
  Widget _buildHomeHeader({List<Widget> children = const <Widget>[]}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final topInset = MediaQuery.paddingOf(context).top;

    final hp = ResponsiveHelper.getResponsiveHorizontalPadding(context).horizontal;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? const [Color(0xFF062A1E), Color(0xFF0C4736)]
              : const [Color(0xFF0B3D2E), Color(0xFF1B6B4A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0B3D2E).withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: EdgeInsets.only(top: topInset + 10, bottom: 14),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: hp),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeaderTopRow(),
            const SizedBox(height: 14),
            Center(child: _buildHomeToggle()),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderTopRow() {
    final localizations = AppLocalizations.of(context)!;
    final name = _currentUser?.name.trim() ?? '';
    final avatarImage = _buildHeaderAvatarImage();

    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.35),
              width: 1.5,
            ),
          ),
          child: CircleAvatar(
            backgroundColor: const Color(0xFF00BFA5),
            backgroundImage: avatarImage,
            child: avatarImage == null
                ? Text(
                    name.isNotEmpty ? name[0].toUpperCase() : 'P',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  )
                : null,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                localizations.welcomeBack,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.75),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                name.isNotEmpty
                    ? localizations.helloUser(name)
                    : localizations.home,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        _buildHeaderActionButton(
          icon: AppIcons.notification,
          tooltip: localizations.notifications,
          badgeCount: _unreadNotificationCount,
          onPressed: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const NotificationHistoryScreen(),
              ),
            );
            _loadData();
          },
        ),
      ],
    );
  }

  Widget _buildHeaderActionButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback? onPressed,
    Color iconColor = Colors.white,
    int badgeCount = 0,
  }) {
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AnimatedPressScale(
            onTap: onPressed,
            semanticLabel: tooltip,
            child: Tooltip(
              message: tooltip,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                  ),
                ),
                child: Icon(icon, size: 20, color: iconColor),
              ),
            ),
          ),
          if (badgeCount > 0)
            Positioned(
              right: 1,
              top: 1,
              child: Container(
                padding: const EdgeInsets.all(3),
                constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                decoration: BoxDecoration(
                  color: Colors.redAccent,
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFF0B3D2E), width: 1.5),
                ),
                child: Text(
                  badgeCount > 99 ? '99+' : badgeCount.toString(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Avatar kaynağını akıllıca belirler: URL → NetworkImage, base64 →
  /// MemoryImage, veri yoksa null (baş harf gösterilir).
  ImageProvider? _buildHeaderAvatarImage() {
    final avatar = _currentUser?.avatar;
    if (avatar == null || avatar.isEmpty) return null;

    if (avatar.startsWith('http://') || avatar.startsWith('https://')) {
      return NetworkImage(avatar);
    }

    try {
      return MemoryImage(base64Decode(avatar));
    } catch (e) {
      debugPrint('Avatar decode hatası: $e');
      return null;
    }
  }

  Widget _buildHomeToggle() {
    return Container(
      height: 40,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.22),
          width: 1,
        ),
      ),
      child: SizedBox(
        width: 220,
        child: Stack(
          children: [
            AnimatedAlign(
              alignment: _homeViewMode == 0 ? Alignment.centerLeft : Alignment.centerRight,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOutCubic,
              child: FractionallySizedBox(
                widthFactor: 0.5,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: AppColors.incomeGradient,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF00BFA5).withValues(alpha: 0.35),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: _buildToggleOption(AppLocalizations.of(context)!.list, 0),
                ),
                Expanded(
                  child: _buildToggleOption(AppLocalizations.of(context)!.calendar, 1),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToggleOption(String text, int mode) {
    final isSelected = _homeViewMode == mode;
    return AnimatedPressScale(
      onTap: () => setState(() => _homeViewMode = mode),
      child: Container(
        alignment: Alignment.center,
        height: double.infinity,
        color: Colors.transparent,
        child: Text(
          text,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.white.withValues(alpha: 0.7),
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            fontSize: 13,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }

  Widget _buildHomeContent() {
    if (_homeViewMode == 1) {
      return Column(
        children: [
          _buildHomeHeader(),
          Expanded(
            child: CalendarScreen(transactions: transactions, isEmbedded: true),
          ),
        ],
      );
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      color: const Color(0xFF00BFA5),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        // Yatay padding yalnızca içerikte kullanılır; yeşil başlık kenarlara
        // tam ulaşsın diye scroll view'in kendisinde yatay boşluk yok.
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHomeHeader(
              children: [
                if (kDebugMode) ...[
                  const SizedBox(height: 12),
                  const SimpleAuthDebugWidget(),
                  const InactivityMonitorWidget(),
                ],
                const SizedBox(height: 12),
                _buildSummaryCard(),
              ],
            ),
            Padding(
              padding: ResponsiveHelper.getResponsiveHorizontalPadding(context),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 12),
                  _buildPriceBar(),
                  const SizedBox(height: 8),
                  if (_kmhAlerts.isNotEmpty) ...[
                    _buildKmhAlertsSection(),
                    const SizedBox(height: 8),
                  ],
                  _buildAllTransactions(),
                  const SizedBox(height: 8),
                  _buildGoalsSection(),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }


  Widget _buildAllTransactions() {
    List<CreditCardTransaction> filteredCCTransactions = _isFilterActive
        ? TransactionFilterService.filterByCards(
            _creditCardTransactions,
            _selectedCardIds,
          )
        : _creditCardTransactions;
    List<Map<String, dynamic>> allTransactions = [];
    if (!_isFilterActive) {
      for (var transaction in transactions) {
        allTransactions.add({
          'type': 'normal',
          'data': transaction,
          'date': transaction.date,
        });
      }
    }
    for (var ccTransaction in filteredCCTransactions) {
      allTransactions.add({
        'type': 'credit_card',
        'data': ccTransaction,
        'date': ccTransaction.transactionDate,
      });
    }

    allTransactions = allTransactions.where((item) {
      final date = item['date'] as DateTime;
      return date.year == _selectedMonth.year &&
          date.month == _selectedMonth.month;
    }).toList();

    allTransactions.sort(
      (a, b) => (b['date'] as DateTime).compareTo(a['date'] as DateTime),
    );

    if (allTransactions.isEmpty) {
      return Padding(
        padding: ResponsiveHelper.getResponsiveHorizontalPadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLocalizations.of(context)!.transactions,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).textTheme.displayLarge?.color,
              ),
            ),
            const SizedBox(height: 8),
            _buildDateFilter(),
            const SizedBox(height: 24),
            Center(
              child: Text(
                'Bu ayda işlem bulunmuyor',
                style: TextStyle(color: Colors.grey.shade500, fontSize: 15),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      );
    }
    Map<String, List<Map<String, dynamic>>> groupedTransactions = {};
    for (var item in allTransactions) {
      final dateKey = _getDateKey(item['date'] as DateTime);
      if (!groupedTransactions.containsKey(dateKey)) {
        groupedTransactions[dateKey] = [];
      }
      groupedTransactions[dateKey]!.add(item);
    }
    final filteredTotal = _isFilterActive
        ? TransactionFilterService.calculateFilteredTotal(
            filteredCCTransactions,
          )
        : 0.0;

    return Padding(
      padding: ResponsiveHelper.getResponsiveHorizontalPadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppLocalizations.of(context)!.transactions,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).textTheme.displayLarge?.color,
                ),
              ),
              if (_creditCards.isNotEmpty)
                IconButton(
                  icon: Icon(
                    AppIcons.filter,
                    color: _isFilterActive
                        ? const Color(0xFF00BFA5)
                        : const Color(0xFF8E8E93),
                    size: 20,
                  ),
                  onPressed: _showFilterDialog,
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: _buildDateFilter(),
          ),
          if (_isFilterActive) ...[
            const SizedBox(height: 8),
            _buildFilterChips(),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF00BFA5).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${AppLocalizations.of(context)!.filteredTotal}:',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  Text(
                    CurrencyHelper.formatAmount(filteredTotal, _currentUser),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF00BFA5),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          ...groupedTransactions.entries.map((entry) {
            double dailyExpenseTotal = 0;
            for (var item in entry.value) {
              if (item['type'] == 'normal') {
                final t = item['data'] as Transaction;
                if (t.type == 'expense') {
                  dailyExpenseTotal += t.amount;
                }
              } else if (item['type'] == 'credit_card') {
                final t = item['data'] as CreditCardTransaction;
                dailyExpenseTotal += t.amount;
              }
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 16, bottom: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _getDateHeader(entry.key),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).textTheme.bodyLarge?.color,
                        ),
                      ),
                      if (dailyExpenseTotal > 0)
                        Text(
                          CurrencyHelper.formatAmount(
                            dailyExpenseTotal,
                            _currentUser,
                          ),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).textTheme.bodyLarge?.color,
                          ),
                        ),
                    ],
                  ),
                ),
                ...entry.value.map((item) {
                  if (item['type'] == 'normal') {
                    return _buildTransactionItem(item['data'] as Transaction);
                  } else {
                    return _buildCreditCardTransactionItem(
                      item['data'] as CreditCardTransaction,
                    );
                  }
                }),
              ],
            );
          }),
        ],
      ),
    );
  }

  String _getDateKey(DateTime date) {
    return '${date.year}-${date.month}-${date.day}';
  }

  String _getDateHeader(String dateKey) {
    final parts = dateKey.split('-');
    final date = DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    if (date == today) {
      return AppLocalizations.of(context)!.today;
    } else if (date == yesterday) {
      return AppLocalizations.of(context)!.yesterday;
    } else {
      return DateFormat(
        'd MMMM y',
        Localizations.localeOf(context).toString(),
      ).format(date);
    }
  }

  Widget _buildTransactionItem(Transaction transaction) {
    final wallet = wallets.firstWhere(
      (w) => w.id == transaction.walletId,
      orElse: () => wallets.isNotEmpty
          ? wallets.first
          : Wallet(
              id: '',
              name: 'Bilinmeyen',
              balance: 0,
              type: 'cash',
              color: '0xFF8E8E93',
              icon: 'cash',
              creditLimit: 0.0,
            ),
    );

    final isIncome = transaction.type == 'income';
    final incomeExpenseColor = isIncome
        ? const Color(0xFF34C759)
        : const Color(0xFFFF3B30);

    // Try to find the category in the loaded categories list
    Category? category;
    try {
      category = _categories.firstWhere(
        (c) => c.name.toLowerCase() == transaction.category.toLowerCase(),
      );
    } catch (_) {
      // Category not found
    }

    Color categoryColor;
    Widget iconWidget;

    if (category != null) {
      categoryColor = category.color;
      iconWidget = Icon(category.icon, size: 24, color: categoryColor);
    } else {
      categoryColor = AppIcons.getCategoryColor(transaction.category);
      if (categoryColor == Colors.grey) {
        categoryColor = incomeExpenseColor;
        iconWidget = AppIcons.getCategoryIcon(
          transaction.category,
          size: 24,
          color: categoryColor,
        );
      } else {
        iconWidget = AppIcons.getCategoryIcon(transaction.category, size: 24);
      }
    }

    return GestureDetector(
      onTap: () async {
        final allWallets = await _getWalletsWithCreditCards();

        if (!mounted) return;

        final result = await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => EditTransactionScreen(
              transaction: transaction,
              wallets: allWallets,
            ),
          ),
        );
        if (result == true) {
          _loadData();
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: ResponsiveHelper.getResponsivePadding(context),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: categoryColor.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: iconWidget,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        transaction.description,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).textTheme.bodyLarge?.color,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              transaction.subCategory != null
                                  ? '${transaction.category} > ${transaction.subCategory} • ${wallet.name}'
                                  : '${transaction.category} • ${wallet.name}',
                              style: const TextStyle(
                                fontSize: 13,
                                color: Color(
                                  0xFF212121,
                                ), // Siyaha yakın çok koyu gri
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (transaction.installments != null) ...[
                            const Text(
                              ' • ',
                              style: TextStyle(color: Color(0xFF8E8E93)),
                            ),
                            Text(
                              '${transaction.currentInstallment}/${transaction.installments} Taksit',
                              style: TextStyle(
                                fontSize: 13,
                                color: Theme.of(
                                  context,
                                ).textTheme.bodySmall?.color,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${isIncome ? '+' : '-'}${CurrencyHelper.formatAmount(transaction.amount, _currentUser)}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: incomeExpenseColor,
                      ),
                    ),
                    if (transaction.images != null &&
                        transaction.images!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      GestureDetector(
                        onTap: () {
                          _showImagePreview(context, transaction.images!);
                        },
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.grey.shade300),
                            image: DecorationImage(
                              image: MemoryImage(
                                base64Decode(transaction.images!.first),
                              ),
                              fit: BoxFit.cover,
                            ),
                          ),
                          child: transaction.images!.length > 1
                              ? Container(
                                  alignment: Alignment.bottomRight,
                                  padding: const EdgeInsets.all(2),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(
                                        alpha: 0.7,
                                      ),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      '+${transaction.images!.length - 1}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                )
                              : null,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCreditCardTransactionItem(CreditCardTransaction transaction) {
    final card = _creditCards[transaction.cardId];
    final color = const Color(0xFFFF3B30);
    final isInstallment = transaction.installmentCount > 1;

    // Try to find the category in the loaded categories list
    Category? category;
    try {
      category = _categories.firstWhere(
        (c) => c.name.toLowerCase() == transaction.category.toLowerCase(),
      );
    } catch (_) {
      // Category not found
    }

    Color categoryColor;
    Widget iconWidget;

    if (category != null) {
      categoryColor = category.color;
      iconWidget = Icon(category.icon, size: 24, color: categoryColor);
    } else {
      categoryColor = AppIcons.getCategoryColor(transaction.category);
      if (categoryColor == Colors.grey) {
        categoryColor = card?.color ?? Colors.blue;
      }
      iconWidget = AppIcons.getCategoryIcon(
        transaction.category,
        size: 24,
        color: categoryColor,
      );
    }

    return GestureDetector(
      onTap: () async {
        if (card != null) {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => EditCreditCardTransactionScreen(
                card: card,
                transaction: transaction,
              ),
            ),
          );
          if (result == true) {
            _loadData();
          }
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: ResponsiveHelper.getResponsivePadding(context),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: categoryColor.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: iconWidget,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        transaction.description,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).textTheme.bodyLarge?.color,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          if (card != null) ...[
                            Flexible(
                              child: Text(
                                '${card.bankName} •••• ${card.last4Digits}',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Theme.of(
                                    context,
                                  ).textTheme.bodySmall?.color,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (isInstallment) ...[
                              const Text(
                                ' • ',
                                style: TextStyle(color: Color(0xFF8E8E93)),
                              ),
                              Text(
                                '${transaction.installmentsPaid}/${transaction.installmentCount} Taksit',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Theme.of(
                                    context,
                                  ).textTheme.bodySmall?.color,
                                ),
                              ),
                            ],
                          ] else ...[
                            Flexible(
                              child: Text(
                                transaction.category,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Theme.of(
                                    context,
                                  ).textTheme.bodySmall?.color,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '-${CurrencyHelper.formatAmount(transaction.amount, _currentUser)}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                    ),
                    if (transaction.images.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      GestureDetector(
                        onTap: () {
                          _showImagePreview(context, transaction.images);
                        },
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.grey.shade300),
                            image: DecorationImage(
                              image: MemoryImage(
                                base64Decode(transaction.images.first),
                              ),
                              fit: BoxFit.cover,
                            ),
                          ),
                          child: transaction.images.length > 1
                              ? Container(
                                  alignment: Alignment.bottomRight,
                                  padding: const EdgeInsets.all(2),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(
                                        alpha: 0.7,
                                      ),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      '+${transaction.images.length - 1}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                )
                              : null,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPriceBar() {
    final usdPrice = _usdRate;
    final eurPrice = _eurRate;
    final onsUsd = _goldOnsUsd;
    final gramTl = _gramAltinTl;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    // Her kur için ayrı renk (koyu temada daha açık tonlar).
    final usdColor = isDark ? const Color(0xFF66BB6A) : const Color(0xFF2E7D32);
    final eurColor = isDark ? const Color(0xFF64B5F6) : const Color(0xFF1565C0);
    final gramColor = isDark ? const Color(0xFFFFD54F) : const Color(0xFFB8860B);
    final onsColor = isDark ? const Color(0xFFCE93D8) : const Color(0xFF7B1FA2);
    final marketClosed = TruncgilService.isFreeMarketClosed(DateTime.now());
    final marketText = TruncgilService.freeMarketStatusMessage(DateTime.now());

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedPressScale(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const ExchangeRatesScreen(),
              ),
            ),
            child: GlassmorphicCard(
              borderRadius: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildPriceItem(
                        label: 'USD',
                        value: usdPrice,
                        prefix: '₺',
                        color: usdColor,
                      ),
                    ),
                    _buildPriceDivider(),
                    Expanded(
                      child: _buildPriceItem(
                        label: 'EUR',
                        value: eurPrice,
                        prefix: '₺',
                        color: eurColor,
                      ),
                    ),
                    _buildPriceDivider(),
                    Expanded(
                      child: _buildPriceItem(
                        label: 'Gram',
                        value: gramTl,
                        prefix: '₺',
                        color: gramColor,
                      ),
                    ),
                    _buildPriceDivider(),
                    Expanded(
                      child: _buildPriceItem(
                        label: 'Ons',
                        value: onsUsd,
                        prefix: r'$',
                        color: onsColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 8, right: 8),
            child: Row(
              children: [
                Icon(
                  marketClosed ? Icons.access_time : Icons.sync,
                  size: 10,
                  color: marketClosed
                      ? Colors.orange.shade700
                      : Colors.green.shade700,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    marketText,
                    style: TextStyle(
                      fontSize: 9,
                      color: marketClosed
                          ? Colors.orange.shade800
                          : Colors.green.shade800,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPriceDivider() {
    return Container(
      width: 1,
      height: 22,
      color: Theme.of(context).dividerColor.withAlpha(50),
      margin: const EdgeInsets.symmetric(vertical: 2),
    );
  }

  Widget _buildPriceItem({
    required String label,
    required double? value,
    required String prefix,
    required Color color,
  }) {
    final display = value != null
        ? '$prefix${NumberFormat('#,##0.00', 'tr_TR').format(value)}'
        : '—';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              color: Color(0xFF8E8E93),
              fontWeight: FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              display,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: color,
                letterSpacing: 0.1,
              ),
              maxLines: 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard() {
    final now = DateTime.now();
    final monthlyTransactions = transactions.where(
      (t) => t.date.month == now.month && t.date.year == now.year,
    );

    final monthlyIncome = monthlyTransactions
        .where((t) => t.type == 'income')
        .fold(0.0, (sum, t) => sum + t.amount);
    final regularMonthlyExpense = monthlyTransactions
        .where((t) => t.type == 'expense')
        .fold(0.0, (sum, t) => sum + t.amount);

    double creditCardMonthlyExpense = 0.0;
    for (final t in _creditCardTransactions) {
      final card = _creditCards[t.cardId];
      if (card == null) {
        continue;
      }

      final effectiveDate = t.installmentStartDate ?? t.transactionDate;

      final statementDay = card.statementDay;
      final dueOffset = card.dueDateOffset;

      final lastDayOfMonth = DateTime(
        effectiveDate.year,
        effectiveDate.month + 1,
        0,
      ).day;
      final adjustedStatementDay = statementDay > lastDayOfMonth
          ? lastDayOfMonth
          : statementDay;

      DateTime statementDate;
      if (effectiveDate.day <= adjustedStatementDay) {
        statementDate = DateTime(
          effectiveDate.year,
          effectiveDate.month,
          adjustedStatementDay,
        );
      } else {
        final nextMonth = DateTime(
          effectiveDate.year,
          effectiveDate.month + 1,
          1,
        );
        final lastDayOfNextMonth = DateTime(
          nextMonth.year,
          nextMonth.month + 1,
          0,
        ).day;
        final nextStatementDay = statementDay > lastDayOfNextMonth
            ? lastDayOfNextMonth
            : statementDay;
        statementDate = DateTime(
          nextMonth.year,
          nextMonth.month,
          nextStatementDay,
        );
      }

      final firstDueDate = statementDate.add(Duration(days: dueOffset));

      if (t.installmentCount <= 1) {
        final isThisMonth =
            firstDueDate.month == now.month && firstDueDate.year == now.year;
        if (isThisMonth) {
          creditCardMonthlyExpense += t.amount;
        }
      } else {
        for (int i = 0; i < t.installmentCount; i++) {
          final installmentDueDate = DateTime(
            firstDueDate.year,
            firstDueDate.month + i,
            firstDueDate.day,
          );
          final isThisMonth =
              installmentDueDate.month == now.month &&
              installmentDueDate.year == now.year;
          if (isThisMonth) {
            creditCardMonthlyExpense += t.installmentAmount;
            break;
          }
        }
      }
    }

    final monthlyExpense = regularMonthlyExpense + creditCardMonthlyExpense;
    final netBalance = monthlyIncome - monthlyExpense;

    // Use pre-calculated credit card debt from state
    final creditCardDebts = _totalCreditCardDebt;

    final kmhDebts = wallets
        .where((w) => w.isKmhAccount && w.balance < 0)
        .fold(0.0, (sum, w) => sum + w.balance.abs());
    final loanDebts = _loans.fold(
      0.0,
      (sum, loan) => sum + loan.remainingAmount,
    );
    final totalDebts = creditCardDebts + kmhDebts + loanDebts;
    final monthName = DateFormat.MMMM().format(now);

    // Kart açıldığında sabit yükseklikli carousel yerine kartın doğal
    // yüksekliğinde tamamı gösterilir; böylece alt bölüm kırpılmaz.
    if (_safeToSpendExpanded) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: _buildSafeToSpendCard(),
      );
    }

    return Column(
      children: [
        SizedBox(
          height: 190,
          child: PageView(
            padEnds: false,
            controller: _pageController,
            children: [
              _buildNetBalanceCard(
                monthName: monthName,
                year: now.year,
                netBalance: netBalance,
                monthlyIncome: monthlyIncome,
                monthlyExpense: monthlyExpense,
              ),
              _buildSafeToSpendSlide(),
              _buildTotalDebtsCard(
                totalDebts: totalDebts,
                creditCardDebts: creditCardDebts,
                kmhDebts: kmhDebts,
                loanDebts: loanDebts,
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            3,
            (index) => Container(
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: _currentPage == index ? 20 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: _currentPage == index
                    ? const Color(0xFF00BFA5)
                    : Color(0xFF00BFA5).withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Net kar kartından sonraki kaydırmalı sayfa: Güvenle Harcanabilir.
  Widget _buildSafeToSpendSlide() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: _buildSafeToSpendCard(),
      ),
    );
  }

  /// Açılma durumu ana ekran tarafından yönetilen Güvenle Harcanabilir kartı.
  Widget _buildSafeToSpendCard() {
    return SafeToSpendCard(
      user: _currentUser,
      refreshToken: transactions.length +
          _loans.length +
          wallets.length +
          _creditCardTransactions.length,
      expanded: _safeToSpendExpanded,
      onExpandedChanged: (value) =>
          setState(() => _safeToSpendExpanded = value),
    );
  }

  Widget _buildNetBalanceCard({
    required String monthName,
    required int year,
    required double netBalance,
    required double monthlyIncome,
    required double monthlyExpense,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: const Color(0xFFE0E0E0),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Expanded(
            child: Container(
              padding: ResponsiveHelper.getResponsivePadding(context),
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
                gradient: LinearGradient(
                  colors: netBalance >= 0
                      ? const [Color(0xFF2E7D32), Color(0xFF43A047)]
                      : const [Color(0xFFC62828), Color(0xFFE53935)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Row(
                children: [
                  Icon(AppIcons.income, color: Colors.white, size: 24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '$monthName $year ${netBalance >= 0 ? AppLocalizations.of(context)!.netGain : AppLocalizations.of(context)!.netLoss}',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.white.withValues(alpha: 0.9),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          CurrencyHelper.formatAmount(
                            netBalance.abs(),
                            _currentUser,
                          ),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: ResponsiveHelper.getResponsivePadding(context),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildDetailedStat(
                  AppLocalizations.of(context)!.income,
                  monthlyIncome,
                  AppIcons.income,
                  const Color(0xFF29CC2F),
                ),
                Container(width: 1, height: 40, color: const Color(0xFFE5E5EA)),
                _buildDetailedStat(
                  AppLocalizations.of(context)!.expense,
                  monthlyExpense,
                  AppIcons.expense,
                  const Color(0xFFEB372A),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTotalDebtsCard({
    required double totalDebts,
    required double creditCardDebts,
    required double kmhDebts,
    required double loanDebts,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: const Color(0xFFE0E0E0),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Expanded(
            child: Container(
              padding: ResponsiveHelper.getResponsivePadding(context),
              decoration: const BoxDecoration(
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                gradient: LinearGradient(
                  colors: [Color(0xFFC62828), Color(0xFFE53935)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Row(
                children: [
                  Icon(AppIcons.wallet, color: Colors.white, size: 24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Toplam Borçlar',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.white.withValues(alpha: 0.9),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          CurrencyHelper.formatAmount(totalDebts, _currentUser),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                if (creditCardDebts > 0)
                  _buildDebtStat(
                    'Kredi Kartı',
                    creditCardDebts,
                    AppIcons.creditCard,
                  ),
                if (kmhDebts > 0) ...[
                  if (creditCardDebts > 0)
                    Container(
                      width: 1,
                      height: 40,
                      color: const Color(0xFFE5E5EA),
                    ),
                  _buildDebtStat('KMH', kmhDebts, AppIcons.bank),
                ],
                if (loanDebts > 0) ...[
                  if (creditCardDebts > 0 || kmhDebts > 0)
                    Container(
                      width: 1,
                      height: 40,
                      color: const Color(0xFFE5E5EA),
                    ),
                  _buildDebtStat('Krediler', loanDebts, AppIcons.money),
                ],
                if (totalDebts == 0)
                  const Expanded(
                    child: Text(
                      'Borç bulunmamaktadır',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF8E8E93), fontSize: 14),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDebtStat(String label, double amount, IconData icon) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: const Color(0xFFEB372A), size: 18),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF8E8E93),
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            CurrencyHelper.formatAmount(amount, _currentUser),
            style: const TextStyle(
              color: Color(0xFFEB372A),
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildDetailedStat(
    String label,
    double amount,
    IconData icon,
    Color color,
  ) {
    return Column(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(height: 8),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF8E8E93),
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          CurrencyHelper.formatAmount(amount, _currentUser),
          style: TextStyle(
            color: color,
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildGoalsSection() {
    if (goals.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: ResponsiveHelper.getResponsiveHorizontalPadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Hedeflerim',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1C1C1E),
                ),
              ),
              TextButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const ManageGoalsScreen(),
                    ),
                  ).then((value) => _loadData());
                },
                child: const Text('Tümünü Gör'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 120,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: goals.length,
              itemBuilder: (context, index) {
                final goal = goals[index];
                final progress = goal.currentAmount / goal.targetAmount;
                return Container(
                  width: 160,
                  margin: const EdgeInsets.only(right: 12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: ResponsiveHelper.getResponsivePadding(context),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          goal.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1C1C1E),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${CurrencyHelper.formatAmount(goal.currentAmount, _currentUser)} / ${CurrencyHelper.formatAmount(goal.targetAmount, _currentUser)}',
                          style: const TextStyle(
                            fontSize: 14,
                            color: Color(0xFF8E8E93),
                          ),
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: progress.clamp(0.0, 1.0),
                            backgroundColor: const Color(0xFFE5E5EA),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              Color(0xFFFDB32A),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _showImagePreview(BuildContext context, List<String> images) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 400,
              child: PageView.builder(
                itemCount: images.length,
                itemBuilder: (context, index) {
                  return InteractiveViewer(
                    minScale: 0.5,
                    maxScale: 4.0,
                    child: Image.memory(
                      base64Decode(images[index]),
                      fit: BoxFit.contain,
                    ),
                  );
                },
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Kapat'),
            ),
          ],
        ),
      ),
    );
  }

  Future<List<Wallet>> _getWalletsWithCreditCards() async {
    final freshWallets = await _dataService.getWallets();
    final List<Wallet> allWallets = freshWallets
        .where((w) => !w.id.startsWith('cc_'))
        .toList();
    final cards = await _creditCardService.getAllCards();
    for (var card in cards) {
      if (card.isActive) {
        allWallets.add(
          Wallet(
            id: 'cc_${card.id}',
            name: '${card.bankName} ${card.cardName} •••• ${card.last4Digits}',
            balance: 0,
            type: 'credit_card',
            color: card.cardColor.toString(),
            icon: 'credit_card',
            creditLimit: card.creditLimit,
          ),
        );
      }
    }

    return allWallets;
  }

  void _showFilterDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kart Filtrele'),
        content: StatefulBuilder(
          builder: (context, setDialogState) {
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: _creditCards.values.map((card) {
                  final isSelected = _selectedCardIds.contains(card.id);
                  return CheckboxListTile(
                    title: Text('${card.bankName} ${card.cardName}'),
                    subtitle: Text('•••• ${card.last4Digits}'),
                    value: isSelected,
                    activeColor: const Color(0xFF00BFA5),
                    onChanged: (value) {
                      setDialogState(() {
                        if (value == true) {
                          _selectedCardIds.add(card.id);
                        } else {
                          _selectedCardIds.remove(card.id);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () {
              setState(() {
                _selectedCardIds.clear();
                _isFilterActive = false;
              });
              Navigator.pop(context);
            },
            child: const Text('Temizle'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
            },
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () {
              setState(() {
                _isFilterActive = _selectedCardIds.isNotEmpty;
              });
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00BFA5),
              foregroundColor: Colors.white,
            ),
            child: const Text('Uygula'),
          ),
        ],
      ),
    );
  }

  Widget _buildDateFilter() {
    final now = DateTime.now();
    final currentMonth = DateTime(now.year, now.month);
    final minMonth = DateTime(2020, 1);
    final canGoBack = _selectedMonth.isAfter(minMonth) || _selectedMonth.month > 1 || _selectedMonth.year > 2020;
    final canGoForward = _selectedMonth.isBefore(currentMonth);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE0E0E0)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            icon: Icon(Icons.chevron_left, size: 18, color: canGoBack ? null : Colors.transparent),
            onPressed: canGoBack ? () => setState(() {
              _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1);
            }) : null,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            visualDensity: VisualDensity.compact,
            splashRadius: 16,
          ),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _selectedMonth,
                firstDate: DateTime(2020),
                lastDate: now,
                helpText: 'Ay seçin',
              );
              if (picked != null) {
                setState(() => _selectedMonth = DateTime(picked.year, picked.month));
              }
            },
            child: Text(
              DateFormat('MMMM yyyy', 'tr_TR').format(_selectedMonth),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: Theme.of(context).textTheme.bodyLarge?.color,
              ),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: Icon(Icons.chevron_right, size: 18, color: canGoForward ? null : Colors.transparent),
            onPressed: canGoForward ? () => setState(() {
              _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1);
            }) : null,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            visualDensity: VisualDensity.compact,
            splashRadius: 16,
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChips() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ..._selectedCardIds.map((cardId) {
          final card = _creditCards[cardId];
          if (card == null) return const SizedBox.shrink();

          return Chip(
            label: Text(
              '${card.bankName} •••• ${card.last4Digits}',
              style: const TextStyle(fontSize: 12),
            ),
            deleteIcon: Icon(FontAwesomeIcons.xmark.data, size: 14),
            onDeleted: () {
              setState(() {
                _selectedCardIds.remove(cardId);
                if (_selectedCardIds.isEmpty) {
                  _isFilterActive = false;
                }
              });
            },
            backgroundColor: const Color(0xFF00BFA5).withValues(alpha: 0.1),
            deleteIconColor: const Color(0xFF00BFA5),
            labelStyle: const TextStyle(color: Color(0xFF00BFA5)),
          );
        }),
        if (_selectedCardIds.isNotEmpty)
          ActionChip(
            label: const Text('Tümünü Temizle', style: TextStyle(fontSize: 12)),
            onPressed: () {
              setState(() {
                _selectedCardIds.clear();
                _isFilterActive = false;
              });
            },
            backgroundColor: Colors.red.withValues(alpha: 0.1),
            labelStyle: const TextStyle(color: Colors.red),
          ),
      ],
    );
  }

  Widget _buildKmhAlertsSection() {
    return Padding(
      padding: ResponsiveHelper.getResponsiveHorizontalPadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'KMH Uyarıları',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1C1C1E),
            ),
          ),
          const SizedBox(height: 12),
          ..._kmhAlerts.map((alert) => _buildKmhAlertCard(alert)),
        ],
      ),
    );
  }

  Widget _buildKmhAlertCard(KmhAlert alert) {
    final isCritical = alert.type == KmhAlertType.limitCritical;
    final color = isCritical
        ? const Color(0xFFFF3B30)
        : const Color(0xFFFDB32A);
    final icon = isCritical ? AppIcons.error : AppIcons.warning;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color, width: 1.5),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  alert.walletName,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).textTheme.bodyLarge?.color,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  alert.message,
                  style: TextStyle(
                    fontSize: 14,
                    color: Theme.of(context).textTheme.bodyMedium?.color,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(FontAwesomeIcons.chevronRight.data, size: 14),
            color: color,
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const KmhListScreen()),
              ).then((_) => _loadData());
            },
          ),
        ],
      ),
    );
  }

  Widget _buildFabMenu() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (_showFabMenu) ...[
          _buildFabMenuItem(
            label: 'Gider Ekle',
            icon: AppIcons.expense,
            color: const Color(0xFFFF5252),
            onTap: () async {
              setState(() => _showFabMenu = false);
              final allWallets = await _getWalletsWithCreditCards();
              if (!mounted) return;
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => AddTransactionScreen(
                    wallets: allWallets,
                    categories: _categories,
                    defaultType: 'expense',
                  ),
                ),
              );
              if (result == true) _loadData();
            },
            index: 5,
          ),
          const SizedBox(height: 12),
          _buildFabMenuItem(
            label: AppLocalizations.of(context)!.addIncome,
            icon: AppIcons.income,
            color: const Color(0xFF4CAF50),
            onTap: () async {
              setState(() => _showFabMenu = false);
              final allWallets = await _dataService.getWallets();
              if (!mounted) return;
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => AddTransactionScreen(
                    wallets: allWallets,
                    categories: _categories,
                    defaultType: 'income',
                  ),
                ),
              );
              if (result == true) _loadData();
            },
            index: 4,
          ),
          const SizedBox(height: 12),
          _buildFabMenuItem(
            label: 'Abonelik & Fatura',
            icon: AppIcons.receipt,
            color: const Color(0xFFFF9800),
            onTap: () async {
              setState(() => _showFabMenu = false);
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const AddSubscriptionBillScreen(),
                ),
              );
              if (result == true) _loadData();
            },
            index: 3,
          ),
          const SizedBox(height: 12),
          _buildFabMenuItem(
            label: 'Fatura Oku',
            icon: Icons.document_scanner,
            color: const Color(0xFF1565C0),
            onTap: () async {
              setState(() => _showFabMenu = false);
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const OcrScanScreen()),
              );
            },
            index: 2,
          ),
          const SizedBox(height: 12),
          _buildFabMenuItem(
            label: AppLocalizations.of(context)!.addWallet,
            icon: AppIcons.wallet,
            color: const Color(0xFF2196F3),
            onTap: () async {
              setState(() => _showFabMenu = false);
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const AddWalletScreen(),
                ),
              );
              if (result == true) _loadData();
            },
            index: 1,
          ),
          const SizedBox(height: 12),
          _buildFabMenuItem(
            label: 'Yatırımlarım',
            icon: Icons.show_chart,
            color: const Color(0xFF9C27B0),
            onTap: () async {
              setState(() => _showFabMenu = false);
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const InvestmentListScreen(),
                ),
              );
              if (mounted) _loadData();
            },
            index: 0,
          ),
          const SizedBox(height: 16),
        ],
        FloatingActionButton(
          onPressed: () {
            setState(() {
              _showFabMenu = !_showFabMenu;
              _fabMenuTimer?.cancel();
              if (_showFabMenu) {
                _fabMenuTimer = Timer(const Duration(seconds: 5), () {
                  if (mounted && _showFabMenu) {
                    setState(() => _showFabMenu = false);
                  }
                });
              }
            });
          },
          backgroundColor: const Color(0xFFE91E63), // Pembe renk
          child: AnimatedRotation(
            turns: _showFabMenu ? 0.125 : 0,
            duration: const Duration(milliseconds: 200),
            child: Icon(
              _showFabMenu ? AppIcons.delete : AppIcons.add,
              color: Colors.white,
              size: 24,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFabMenuItem({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    required int index,
  }) {
    return TweenAnimationBuilder<double>(
      duration: Duration(milliseconds: 150 + (index * 40)),
      curve: Curves.easeOutBack,
      tween: Tween<double>(begin: 0.0, end: 1.0),
      builder: (context, value, child) {
        return Transform.scale(
          scale: value,
          alignment: Alignment.centerRight,
          child: Opacity(
            opacity: value.clamp(0.0, 1.0),
            child: child,
          ),
        );
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(15),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Text(
              label,
              style: TextStyle(
                color: Theme.of(context).textTheme.bodyMedium?.color?.withAlpha(180) ?? const Color(0xFF8E8E93),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 12),
          FloatingActionButton(
            heroTag: label,
            onPressed: onTap,
            backgroundColor: color,
            mini: false,
            child: Icon(icon, color: Colors.white, size: 20),
          ),
        ],
      ),
    );
  }
}
