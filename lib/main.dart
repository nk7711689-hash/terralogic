import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'core/language_controller.dart';
import 'core/farm_session_service.dart';
import 'core/terra_theme.dart';
import 'features/home/presentation/screens/home_dashboard_screen.dart';
import 'features/management/presentation/screens/data_management_screen.dart';
import 'features/weather_climate/presentation/screens/weather_climate_home_screen.dart';
import 'package:terralogic/features/analytics_finance/presentation/screens/analytics_finance_screen.dart';
import 'package:terralogic/shared/widgets/farm_empty_state.dart';
import 'shared/widgets/terra_splash_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TerraLogicApp(initializeStartup: _initializeStartup));
}

Future<void> _initializeStartup() async {
  await Firebase.initializeApp();
  FarmSessionService.initialize();
}

class TerraLogicApp extends StatelessWidget {
  const TerraLogicApp({super.key, this.initializeStartup});

  final Future<void> Function()? initializeStartup;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AppLanguage.isArabic,
      builder: (context, isArabic, _) {
        return ValueListenableBuilder<bool>(
          valueListenable: TerraTheme.isDarkMode,
          builder: (context, isDark, _) {
            return MaterialApp(
              title: 'TerraLogic',
              debugShowCheckedModeBanner: false,
              theme: TerraTheme.light(),
              darkTheme: TerraTheme.dark(),
              themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
              home: initializeStartup == null
                  ? const TerraSplashScreen()
                  : _StartupGate(initialize: initializeStartup!),
            );
          },
        );
      },
    );
  }
}

class _StartupGate extends StatefulWidget {
  const _StartupGate({required this.initialize});

  final Future<void> Function() initialize;

  @override
  State<_StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<_StartupGate> {
  Timer? _minimumSplashTimer;
  bool _minimumSplashElapsed = false;
  bool _startupComplete = false;
  Object? _startupError;

  @override
  void initState() {
    super.initState();
    _minimumSplashTimer = Timer(const Duration(milliseconds: 3500), () {
      if (!mounted) return;
      setState(() => _minimumSplashElapsed = true);
    });
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      await widget.initialize().timeout(const Duration(seconds: 20));
      if (!mounted) return;
      setState(() => _startupComplete = true);
    } catch (error, stackTrace) {
      developer.log(
        'TerraLogic startup initialization failed',
        name: 'TerraLogic',
        error: error,
        stackTrace: stackTrace,
      );
      if (!mounted) return;
      setState(() => _startupError = error);
    }
  }

  @override
  void dispose() {
    _minimumSplashTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Widget destination;
    if (!_minimumSplashElapsed) {
      destination = const TerraSplashScreen();
    } else if (_startupError != null) {
      destination = const _StartupErrorScreen();
    } else if (_startupComplete) {
      destination = const _AuthGate();
    } else {
      destination = const TerraSplashScreen();
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: KeyedSubtree(
        key: ValueKey<Type>(destination.runtimeType),
        child: destination,
      ),
    );
  }
}

class _StartupErrorScreen extends StatelessWidget {
  const _StartupErrorScreen();

  @override
  Widget build(BuildContext context) {
    final isArabic = AppLanguage.isArabic.value;
    return Scaffold(
      backgroundColor: TerraTheme.pageBackground(context),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 46,
                color: TerraTheme.forest,
              ),
              const SizedBox(height: 14),
              Text(
                isArabic
                    ? 'تعذر تهيئة التطبيق. يرجى إعادة فتحه.'
                    : 'The app could not start. Please reopen it.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: TerraTheme.textColor(context),
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    if (Firebase.apps.isEmpty) {
      return const _AuthLoadingScreen();
    }

    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const _AuthStateError();
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _AuthLoadingScreen();
        }
        final isGuest = snapshot.data == null;
        return MainNavigationScreen(
          key: ValueKey<bool>(isGuest),
          isGuest: isGuest,
        );
      },
    );
  }
}

class _AuthLoadingScreen extends StatelessWidget {
  const _AuthLoadingScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TerraTheme.pageBackground(context),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image(
              image: const AssetImage('assets/images/logo.png'),
              width: 72,
              height: 72,
            ),
            SizedBox(height: 12),
            Text(
              'TerraLogic',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            SizedBox(height: 20),
            CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}

class _AuthStateError extends StatelessWidget {
  const _AuthStateError();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TerraTheme.pageBackground(context),
      body: Center(child: Text('تعذر التحقق من حالة تسجيل الدخول')),
    );
  }
}

class MainNavigationScreen extends StatefulWidget {
  final bool isGuest;

  const MainNavigationScreen({super.key, this.isGuest = false});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _currentIndex = 0;

  void _navigateToTab(int index) {
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ValueListenableBuilder<bool>(
      valueListenable: AppLanguage.isArabic,
      builder: (context, isArabic, _) {
        final canViewFinance = FarmSessionService.canViewFinancials;
        final hasFarm = FarmSessionService.currentFarmCode.trim().isNotEmpty;

        final List<Widget> screens = [
          HomeDashboardScreen(
            isArabic: isArabic,
            onNavigateTab: _navigateToTab,
            isGuest: widget.isGuest,
          ),
          widget.isGuest || !hasFarm
              ? FarmEmptyState(isArabic: isArabic, showLoginButton: true)
              : DataManagementScreen(isArabic: isArabic),
          widget.isGuest || !hasFarm
              ? FarmEmptyState(isArabic: isArabic, showLoginButton: true)
              : canViewFinance
              ? AnalyticsFinanceScreen(isArabic: isArabic)
              : _buildRestrictedFinanceView(isArabic),
          WeatherClimateHomeScreen(isArabic: isArabic),
        ];

        return Directionality(
          textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
          child: Scaffold(
            // لا يوجد AppBar هنا حتى لا يتكرر الشريط العلوي مع الشاشات الداخلية
            body: screens[_currentIndex.clamp(0, screens.length - 1)],
            bottomNavigationBar: Container(
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                border: Border(
                  top: BorderSide(
                    color: TerraTheme.borderColor(context),
                    width: 1,
                  ),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Color(0x0A000000),
                    blurRadius: 10,
                    offset: Offset(0, -3),
                  ),
                ],
              ),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  child: SizedBox(
                    height: 52,
                    child: Row(
                      children: [
                        Expanded(
                          child: _buildNavItem(
                            0,
                            Icons.home_rounded,
                            isArabic ? 'الرئيسية' : 'Home',
                            isArabic,
                          ),
                        ),
                        Expanded(
                          child: _buildNavItem(
                            1,
                            Icons.agriculture_rounded,
                            isArabic ? 'المحاصيل' : 'Crops',
                            isArabic,
                          ),
                        ),
                        Expanded(
                          child: _buildNavItem(
                            2,
                            Icons.bar_chart_rounded,
                            isArabic ? 'التقارير' : 'Reports',
                            isArabic,
                          ),
                        ),
                        Expanded(
                          child: _buildNavItem(
                            3,
                            Icons.wb_sunny_rounded,
                            isArabic ? 'المناخ' : 'Climate',
                            isArabic,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildRestrictedFinanceView(bool isAr) {
    return Scaffold(
      backgroundColor: TerraTheme.pageBackground(context),
      appBar: AppBar(
        title: Text(
          isAr ? 'التحليل المالي' : 'Financial Analytics',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: TerraTheme.raisedSurfaceColor(context),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.lock_person_rounded,
                  size: 48,
                  color: Colors.orange.shade800,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                isAr ? 'القسم المالي محجوب' : 'Financial Analytics Restricted',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isAr
                    ? 'لا تتوفر لهذا الحساب صلاحية عرض البيانات المالية. يحدد المالك الوصول لكل نطاق، وتُقيّد الصلاحية افتراضيًا حتى اعتمادها.'
                    : 'This account has no financial access. The owner controls each scope, and access stays restricted until explicitly granted.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade600,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label, bool isArabic) {
    final isSelected = _currentIndex == index;
    final isDark = TerraTheme.isDark(context);
    final selectedColor = isDark
        ? TerraTheme.darkGreen
        : const Color(0xFF145C43);
    final unselectedColor = isDark
        ? TerraTheme.darkMutedText
        : const Color(0xFF73887F);
    return GestureDetector(
      onTap: () => setState(() => _currentIndex = index),
      behavior: HitTestBehavior.opaque,
      child: Center(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeInOut,
          padding: isSelected
              ? const EdgeInsets.symmetric(horizontal: 8, vertical: 7)
              : const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
          decoration: BoxDecoration(
            color: isSelected
                ? (isDark
                      ? TerraTheme.darkRaisedSurface
                      : const Color(0xFFE8F4E9))
                : Colors.transparent,
            borderRadius: BorderRadius.circular(22),
          ),
          child: isSelected
              ? FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 19, color: selectedColor),
                      const SizedBox(width: 5),
                      Text(
                        label,
                        style: TextStyle(
                          color: selectedColor,
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 21, color: unselectedColor),
                    const SizedBox(height: 3),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: unselectedColor,
                        fontWeight: FontWeight.w600,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
