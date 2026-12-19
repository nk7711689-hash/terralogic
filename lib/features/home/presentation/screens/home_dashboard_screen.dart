import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'package:terralogic/core/cloudinary_service.dart';
import 'package:terralogic/core/farm_session_service.dart';
import 'package:terralogic/core/language_controller.dart';
import 'package:terralogic/core/notification_service.dart';
import 'package:terralogic/core/terra_theme.dart';
import 'package:terralogic/features/ai_plant_doctor/presentation/screens/plant_doctor_screen.dart';
import 'package:terralogic/features/home/presentation/screens/market_card_text.dart';
import 'package:terralogic/features/management/presentation/screens/notifications_screen.dart';
import 'package:terralogic/features/weather_climate/data/market_service.dart';
import 'package:terralogic/features/weather_climate/presentation/screens/market_news_screen.dart';
import 'package:terralogic/shared/widgets/terra_auth_visuals.dart';
import 'package:terralogic/shared/widgets/terra_drawer.dart';
import 'package:terralogic/auth_screens.dart';
import 'package:terralogic/signup_screen.dart';

class HomeDashboardScreen extends StatefulWidget {
  final bool isArabic;
  final Function(int) onNavigateTab;
  final bool isGuest;

  const HomeDashboardScreen({
    super.key,
    required this.isArabic,
    required this.onNavigateTab,
    this.isGuest = false,
  });

  @override
  State<HomeDashboardScreen> createState() => _HomeDashboardScreenState();
}

class _HomeDashboardScreenState extends State<HomeDashboardScreen> {
  final _tasksCollection = FirebaseFirestore.instance.collection('farm_tasks');
  final _marketService = MarketService();

  String get _farmCode => FarmSessionService.currentFarmCode;
  bool get _canManageTasks => FarmSessionService.isManager;
  List<Map<String, String>> _marketNews = [];
  bool _isMarketLoading = true;
  bool _isMarketOffline = false;
  Timer? _harvestReminderTimer;
  bool _isCheckingHarvestReminders = false;

  @override
  void initState() {
    super.initState();
    FarmSessionService.currentUserProfile.addListener(
      _onCurrentUserProfileChanged,
    );
    _harvestReminderTimer = Timer.periodic(
      const Duration(hours: 1),
      (_) => _onCurrentUserProfileChanged(),
    );
    _onCurrentUserProfileChanged();
    _loadMarketNews();
  }

  @override
  void dispose() {
    FarmSessionService.currentUserProfile.removeListener(
      _onCurrentUserProfileChanged,
    );
    _harvestReminderTimer?.cancel();
    super.dispose();
  }

  void _onCurrentUserProfileChanged() {
    unawaited(_checkUpcomingHarvestReminders());
  }

  Future<void> _checkUpcomingHarvestReminders() async {
    if (!mounted || widget.isGuest || _isCheckingHarvestReminders) return;
    final farmCode = _farmCode.trim();
    if (farmCode.isEmpty || !FarmSessionService.canManageFarmSettings) return;

    _isCheckingHarvestReminders = true;
    try {
      await FarmNotificationService.checkUpcomingHarvestReminders(
        farmCode: farmCode,
        shouldContinue: () =>
            mounted &&
            !widget.isGuest &&
            FarmSessionService.currentFarmCode.trim() == farmCode,
      );
    } catch (error, stackTrace) {
      developer.log(
        'Failed to check upcoming harvest reminders for $farmCode',
        name: 'HomeDashboardScreen',
        error: error,
        stackTrace: stackTrace,
      );
    } finally {
      _isCheckingHarvestReminders = false;
    }
  }

  Future<void> _loadMarketNews() async {
    final result = await _marketService.fetchMarketNewsWithCache();
    if (!mounted) return;
    setState(() {
      _marketNews = result.articles;
      _isMarketOffline = result.isOffline;
      _isMarketLoading = false;
    });
  }

  void _openMarketNews({Map<String, String>? selectedArticle}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MarketNewsScreen(
          isArabic: widget.isArabic,
          selectedArticle: selectedArticle,
        ),
      ),
    );
  }

  Future<void> _copyMarketHeadline(
    String title,
    String source,
    bool isAr,
  ) async {
    final copyLines = <String>[
      if (title.isNotEmpty) title,
      if (source.isNotEmpty) '${isAr ? 'المصدر' : 'Source'}: $source',
    ];
    if (copyLines.isEmpty) return;

    await Clipboard.setData(ClipboardData(text: copyLines.join('\n')));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isAr ? 'تم نسخ الخبر والمصدر' : 'Copied headline and source',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = widget.isArabic;

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: ValueListenableBuilder<Map<String, dynamic>?>(
        valueListenable: FarmSessionService.currentUserProfile,
        builder: (context, profile, __) => Scaffold(
          drawer: TerraDrawer(
            isArabic: isAr,
            onNavigateTab: widget.onNavigateTab,
          ),
          backgroundColor: TerraTheme.pageBackground(context),
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            centerTitle: true,
            titleSpacing: 0,
            automaticallyImplyLeading: false,
            toolbarHeight: 58,
            leadingWidth: 56,
            leading: widget.isGuest
                ? Builder(
                    builder: (drawerContext) => IconButton(
                      tooltip: isAr ? 'القائمة' : 'Menu',
                      onPressed: () => Scaffold.of(drawerContext).openDrawer(),
                      icon: const Icon(Icons.menu_rounded),
                    ),
                  )
                : (isAr ? _buildAvatarButton(profile, isAr) : null),
            title: Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const TerraLogoMark(size: 25),
                  const SizedBox(width: 5),
                  Text(
                    'TerraLogic',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              if (widget.isGuest)
                _buildLanguageButton(isAr)
              else ...[
                StreamBuilder<int>(
                  stream: FarmNotificationService.getUnreadCountStream(
                    _farmCode,
                  ),
                  builder: (context, snapshot) {
                    final count = snapshot.data ?? 0;
                    return Stack(
                      alignment: Alignment.topRight,
                      children: [
                        IconButton(
                          icon: Icon(
                            Icons.notifications_none_rounded,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          tooltip: isAr ? 'الإشعارات' : 'Notifications',
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  NotificationsScreen(isArabic: isAr),
                            ),
                          ),
                        ),
                        if (count > 0)
                          Positioned(
                            top: 6,
                            right: 6,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(
                                color: Colors.red,
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                count > 9 ? '9+' : '$count',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                if (!isAr) _buildAvatarButton(profile, isAr),
                const SizedBox(width: 8),
              ],
            ],
          ),
          body: widget.isGuest || _farmCode.isEmpty
              ? _buildGuestHome(isAr)
              : ListView(
                  padding: const EdgeInsets.fromLTRB(14, 2, 14, 12),
                  children: [
                    const SizedBox(height: 6),
                    _buildOverviewCards(isAr),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildSectionTitle(
                          isAr ? 'قائمة المهام والأوامر' : 'Tasks & Orders',
                          Icons.view_stream_rounded,
                        ),
                        if (_canManageTasks)
                          OutlinedButton(
                            onPressed: () => _showTaskEditor(),
                            child: Text(isAr ? '+ إضافة مهمة' : '+ Add task'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 36),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              foregroundColor: TerraTheme.forest,
                              side: BorderSide(
                                color: TerraTheme.forest.withValues(alpha: .45),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    _buildTaskFeed(isAr),
                    const SizedBox(height: 6),
                    _buildHomeMarketSection(isAr),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildAvatarButton(Map<String, dynamic>? profile, bool isAr) {
    return Builder(
      builder: (context) {
        final photoUrl = profile?['photo_url']?.toString();
        final hasPhoto = photoUrl?.trim().isNotEmpty == true;
        final name = FarmSessionService.currentUserName.trim();
        final initial = name.isEmpty ? 'T' : name[0].toUpperCase();
        return IconButton(
          tooltip: isAr ? 'الحساب والقائمة' : 'Account and menu',
          onPressed: () => Scaffold.of(context).openDrawer(),
          icon: CircleAvatar(
            radius: 19,
            backgroundColor: TerraTheme.sage.withValues(alpha: .4),
            child: hasPhoto
                ? ClipOval(
                    child: Image.network(
                      photoUrl!.trim(),
                      width: 38,
                      height: 38,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Text(
                        initial,
                        style: const TextStyle(
                          color: TerraTheme.forest,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  )
                : Text(
                    initial,
                    style: const TextStyle(
                      color: TerraTheme.forest,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
        );
      },
    );
  }

  Widget _buildLanguageButton(bool isAr) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 10),
      child: IconButton(
        tooltip: isAr ? 'English' : 'العربية',
        onPressed: AppLanguage.toggleLanguage,
        icon: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.transparent,
            border: Border.all(
              color: Theme.of(
                context,
              ).colorScheme.primary.withValues(alpha: 0.35),
              width: 1.2,
            ),
          ),
          child: Icon(
            Icons.language_rounded,
            color: Theme.of(context).colorScheme.primary,
            size: 19,
          ),
        ),
      ),
    );
  }

  Widget _buildGuestHome(bool isAr) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      children: [
        _buildOverviewCards(isAr),
        const SizedBox(height: 10),
        _buildFarmOnboardingCard(isAr),
        const SizedBox(height: 10),
        _buildHomeMarketSection(isAr),
      ],
    );
  }

  Widget _buildOverviewCards(bool isAr) {
    return Container(
      decoration: BoxDecoration(
        color: TerraTheme.surfaceColor(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: TerraTheme.borderColor(context)),
        boxShadow: [
          BoxShadow(
            color: TerraTheme.ink.withValues(alpha: .055),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          clipBehavior: Clip.antiAlias,
          children: [
            const Positioned(
              top: 12,
              left: 12,
              right: 12,
              bottom: 61,
              child: Align(
                alignment: Alignment.centerRight,
                child: FractionallySizedBox(
                  widthFactor: 0.43,
                  heightFactor: 1,
                  alignment: Alignment.centerRight,
                  child: _PlantDiagnosisIllustration(),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 11),
              child: Column(
                children: [
                  SizedBox(
                    height: 116,
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Row(
                        children: [
                          Expanded(
                            flex: 57,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.eco_rounded,
                                      size: 17,
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.primary,
                                    ),
                                    const SizedBox(width: 5),
                                    Expanded(
                                      child: Text(
                                        isAr
                                            ? 'شخّص نبتتك بسهولة'
                                            : 'Diagnose your plant easily',
                                        textAlign: isAr
                                            ? TextAlign.right
                                            : TextAlign.left,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 17,
                                          height: 1.2,
                                          fontWeight: FontWeight.w800,
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onSurface,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  isAr
                                      ? 'التقط صورة لنبتتك واحصل على تشخيص وعلاج مناسب'
                                      : 'Get a diagnosis and care tips from a plant photo',
                                  textAlign: isAr
                                      ? TextAlign.right
                                      : TextAlign.left,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    height: 1.35,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Expanded(flex: 43, child: SizedBox.shrink()),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 40,
                    child: ElevatedButton.icon(
                      onPressed: () => _openPlantDiagnosis(isAr),
                      icon: const Icon(Icons.camera_alt_rounded, size: 18),
                      label: Text(
                        isAr
                            ? 'صوّر نبتتك وابدأ التشخيص'
                            : 'Take a photo to start diagnosis',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openPlantDiagnosis(bool isAr) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            PlantDoctorScreen(isArabic: isAr, openDiagnosisOnStart: true),
      ),
    );
  }

  Widget _buildFarmOnboardingCard(bool isAr) {
    return Container(
      decoration: BoxDecoration(
        color: TerraTheme.surfaceColor(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: TerraTheme.borderColor(context)),
        boxShadow: [
          BoxShadow(
            color: TerraTheme.ink.withValues(alpha: .045),
            blurRadius: 15,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            isAr
                                ? 'أدر مزرعتك ومواردك بذكاء'
                                : 'Manage your farm and resources smartly',
                            textAlign: isAr ? TextAlign.right : TextAlign.left,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontSize: 16,
                              height: 1.2,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isAr
                                ? 'أنشئ مزرعتك أو سجّل الدخول للانضمام'
                                : 'Create a farm or sign in to join one',
                            textAlign: isAr ? TextAlign.right : TextAlign.left,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                              fontSize: 12,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    const _AiAgricultureIllustration(),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 40,
                child: ElevatedButton.icon(
                  onPressed: _startFarmCreation,
                  icon: const Icon(Icons.add_business_rounded, size: 18),
                  label: Text(
                    isAr ? 'إنشاء مزرعة جديدة' : 'Create a new farm',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 40,
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                  ),
                  icon: const Icon(Icons.login_rounded, size: 18),
                  label: Text(
                    isAr ? 'الدخول إلى مزرعة' : 'Sign in to a farm',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    foregroundColor: Theme.of(context).colorScheme.primary,
                    side: BorderSide(
                      color: Theme.of(
                        context,
                      ).colorScheme.primary.withValues(alpha: .5),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _startFarmCreation() {
    final Widget destination = FirebaseAuth.instance.currentUser == null
        ? const SignUpScreen()
        : const CreateFarmScreen();
    Navigator.push(context, MaterialPageRoute(builder: (_) => destination));
  }

  Widget _buildHomeMarketSection(bool isAr) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                isAr ? 'أخبار وأسعار السوق' : 'Market News & Prices',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (_isMarketOffline && _marketNews.isNotEmpty) ...[
              Text(
                isAr ? 'دون اتصال' : 'Offline',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 10,
                ),
              ),
              const SizedBox(width: 4),
            ],
            TextButton(
              onPressed: () => _openMarketNews(),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 6),
              ),
              child: Text(
                isAr ? 'عرض الكل' : 'See all',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        if (_isMarketLoading)
          SizedBox(
            height: 180,
            child: Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          )
        else if (_marketNews.isEmpty)
          Container(
            height: 180,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: TerraTheme.surfaceColor(context),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: TerraTheme.borderColor(context)),
            ),
            child: Text(
              isAr
                  ? (_isMarketOffline
                        ? 'لا توجد أخبار محفوظة للعرض دون اتصال'
                        : 'لا توجد أخبار سوق حالياً')
                  : (_isMarketOffline
                        ? 'No cached news is available offline'
                        : 'No market news available right now'),
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
          )
        else
          SizedBox(
            height: 180,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _marketNews.length,
              separatorBuilder: (_, _) => const SizedBox(width: 9),
              itemBuilder: (context, index) =>
                  _buildHomeMarketCard(_marketNews[index], isAr),
            ),
          ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _buildHomeMarketCard(Map<String, String> item, bool isAr) {
    final title = item['title']?.trim() ?? '';
    final source = item['source']?.trim() ?? '';
    final price = item['price']?.trim();
    final description = item['description']?.trim() ?? '';
    final imageUrl = item['image_url']?.trim() ?? '';
    final summary =
        distinctMarketCardSummary(title, price ?? '') ??
        distinctMarketCardSummary(title, description);

    return InkWell(
      onTap: () => _openMarketNews(selectedArticle: item),
      onLongPress: () => _copyMarketHeadline(title, source, isAr),
      borderRadius: BorderRadius.circular(17),
      child: Container(
        width: 188,
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: TerraTheme.surfaceColor(context),
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: TerraTheme.borderColor(context)),
          boxShadow: [
            BoxShadow(
              color: TerraTheme.ink.withValues(alpha: .045),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: SizedBox(
                height: 52,
                child: imageUrl.isEmpty
                    ? _buildMarketCardFallbackImage()
                    : Image.network(
                        imageUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) =>
                            _buildMarketCardFallbackImage(),
                      ),
              ),
            ),
            const SizedBox(height: 7),
            Text(
              title,
              maxLines: 3,
              overflow: TextOverflow.fade,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 14,
                height: 1.2,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 3),
            if (summary != null)
              Text(
                summary,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 10,
                  height: 1.25,
                ),
              ),
            const SizedBox(height: 3),
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.bottomStart,
                child: SingleChildScrollView(
                  child: Directionality(
                    textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.source_outlined,
                          color: TerraTheme.sage,
                          size: 1,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text:
                                      '${isAr ? 'المصدر: ' : 'Source: '}$source',
                                  style: TextStyle(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (source.isEmpty)
                                  TextSpan(
                                    text: isAr ? 'غير متاح' : 'Unavailable',
                                    style: TextStyle(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                      fontSize: 10,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMarketCardFallbackImage() {
    return Image.asset(
      'assets/images/news_fallback.jpeg',
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => Container(
        color: TerraTheme.raisedSurfaceColor(context),
        alignment: Alignment.center,
        child: Icon(
          Icons.eco_rounded,
          color: Theme.of(context).colorScheme.primary,
          size: 23,
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary, size: 19),
        const SizedBox(width: 7),
        Text(
          title,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  Widget _buildTaskFeed(bool isAr) {
    if (_farmCode.isEmpty) {
      return _buildEmptyFeed(isAr);
    }
    return StreamBuilder<QuerySnapshot>(
      stream: _tasksCollection
          .where('farm_code', isEqualTo: _farmCode)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _buildFeedMessage(
            isAr ? 'تعذر تحميل المهام' : 'Unable to load tasks',
          );
        }
        if (!snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.all(28),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final docs = [...snapshot.data!.docs];
        docs.sort((a, b) {
          final aDate = _taskDate(a);
          final bDate = _taskDate(b);
          return bDate.compareTo(aDate);
        });
        if (docs.isEmpty) return _buildEmptyFeed(isAr);
        return SizedBox(
          height: 180,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var index = 0; index < docs.length; index++) ...[
                  if (index > 0) const SizedBox(width: 10),
                  SizedBox(
                    width: 300,
                    child: _buildTaskCard(docs[index], isAr),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  DateTime _taskDate(QueryDocumentSnapshot doc) {
    final value = (doc.data() as Map<String, dynamic>)['created_at'];
    return value is Timestamp ? value.toDate() : DateTime(1970);
  }

  Widget _buildEmptyFeed(bool isAr) {
    return _buildFeedMessage(
      isAr ? 'لا توجد مهام حتى الآن' : 'No tasks yet',
      subtitle: _canManageTasks
          ? (isAr ? 'أضف أول مهمة للفريق' : 'Add the first task for your team')
          : (isAr ? 'ستظهر مهام الفريق هنا' : 'Team tasks will appear here'),
    );
  }

  Widget _buildFeedMessage(String title, {String? subtitle}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 18),
      decoration: BoxDecoration(
        color: TerraTheme.surfaceColor(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: TerraTheme.borderColor(context)),
      ),
      child: Column(
        children: [
          const Icon(Icons.task_alt_rounded, color: TerraTheme.sage, size: 32),
          const SizedBox(height: 8),
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTaskCard(QueryDocumentSnapshot doc, bool isAr) {
    final data = doc.data() as Map<String, dynamic>;
    final likes = List<String>.from(data['likes'] ?? const []);
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final liked = uid != null && likes.contains(uid);
    final date = _taskDate(doc);
    final storedTitle = (data['title'] ?? data['task_title'])
        ?.toString()
        .trim();
    final storedDescription = (data['description'] ?? data['task_description'])
        ?.toString()
        .trim();
    final legacyText = data['text']?.toString().trim() ?? '';
    final lineBreak = legacyText.indexOf('\n');
    final title = storedTitle?.isNotEmpty == true
        ? storedTitle!
        : lineBreak < 0
        ? legacyText
        : legacyText.substring(0, lineBreak).trim();
    final description = storedDescription?.isNotEmpty == true
        ? storedDescription!
        : storedTitle?.isNotEmpty == true
        ? legacyText
        : lineBreak < 0
        ? ''
        : legacyText.substring(lineBreak + 1).trim();
    final authorName = data['author_name']?.toString().trim().isNotEmpty == true
        ? data['author_name'].toString().trim()
        : (isAr ? 'مستخدم' : 'User');
    final imageUrl =
        (data['image_url'] ?? data['imageUrl'])?.toString().trim() ?? '';

    return SizedBox(
      height: 180,
      child: Card(
        margin: EdgeInsets.zero,
        elevation: 1,
        shadowColor: Colors.black.withValues(alpha: .06),
        color: TerraTheme.surfaceColor(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: TerraTheme.borderColor(context)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 17,
                    backgroundColor: TerraTheme.sage.withValues(alpha: .45),
                    child: Text(
                      authorName[0].toUpperCase(),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          authorName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          _formatDate(date, isAr),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_canManageTasks)
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_horiz_rounded, size: 22),
                      padding: EdgeInsets.zero,
                      onSelected: (value) {
                        if (value == 'edit') {
                          _showTaskEditor(doc: doc);
                        } else {
                          _deleteTask(doc.id, isAr);
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'edit',
                          child: Text(isAr ? 'تعديل' : 'Edit'),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Text(isAr ? 'حذف' : 'Delete'),
                        ),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (imageUrl.isNotEmpty) ...[
                      InkWell(
                        onTap: () => _showTaskDetails(
                          title: title,
                          description: description,
                          authorName: authorName,
                          date: date,
                          imageUrl: imageUrl,
                          isArabic: isAr,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          width: 54,
                          child: TaskImagePreview(
                            imageUrl: imageUrl,
                            isArabic: isAr,
                            height: 64,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Expanded(
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => _showTaskDetails(
                            title: title,
                            description: description,
                            authorName: authorName,
                            date: date,
                            imageUrl: imageUrl,
                            isArabic: isAr,
                          ),
                          borderRadius: BorderRadius.circular(10),
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (title.isNotEmpty)
                                  Text(
                                    title,
                                    style: TextStyle(
                                      fontSize: 15,
                                      height: 1.35,
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurface,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                if (description.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    description,
                                    style: TextStyle(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                      fontSize: 13,
                                      height: 1.3,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 8),
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => _toggleLike(doc.id, liked),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          color: liked
                              ? Colors.redAccent.withValues(alpha: .08)
                              : TerraTheme.raisedSurfaceColor(context),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              liked
                                  ? Icons.thumb_up_alt_rounded
                                  : Icons.thumb_up_alt_outlined,
                              size: 17,
                              color: liked ? Colors.redAccent : Colors.grey,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              '${likes.length}',
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: InkWell(
                      onTap: () => _showComments(doc, isAr),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          color: TerraTheme.raisedSurfaceColor(context),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.mode_comment_outlined,
                              size: 17,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              isAr ? 'تعليقات' : 'Comments',
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime date, bool isAr) {
    if (date.year == 1970) return isAr ? 'الآن' : 'Now';
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '${date.day}/${date.month}/${date.year} $hour:$minute';
  }

  Future<void> _toggleLike(String taskId, bool liked) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await _tasksCollection.doc(taskId).update({
      'likes': liked
          ? FieldValue.arrayRemove([uid])
          : FieldValue.arrayUnion([uid]),
    });
  }

  Future<void> _deleteTask(String taskId, bool isAr) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isAr ? 'حذف المهمة؟' : 'Delete task?'),
        content: Text(
          isAr
              ? 'سيتم حذف المهمة نهائياً.'
              : 'This task will be permanently deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(isAr ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(isAr ? 'حذف' : 'Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) await _tasksCollection.doc(taskId).delete();
  }

  Future<void> _showTaskEditor({QueryDocumentSnapshot? doc}) async {
    final notificationFailed = await showDialog<bool>(
      context: context,
      builder: (_) => TaskEditorDialog(
        isArabic: widget.isArabic,
        farmCode: _farmCode,
        task: doc,
      ),
    );
    if (!mounted || notificationFailed != true) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          widget.isArabic
              ? 'تمت إضافة المهمة، لكن تعذر إرسال إشعار الفريق.'
              : 'Task added, but the team notification could not be sent.',
        ),
      ),
    );
  }

  Future<void> _showTaskDetails({
    required String title,
    required String description,
    required String authorName,
    required DateTime date,
    required String imageUrl,
    required bool isArabic,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (_) => TaskDetailsDialog(
        title: title,
        description: description,
        authorName: authorName,
        timestamp: _formatDate(date, isArabic),
        imageUrl: imageUrl,
        isArabic: isArabic,
      ),
    );
  }

  Future<void> _showComments(QueryDocumentSnapshot task, bool isAr) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: TerraTheme.surfaceColor(context),
      builder: (_) => TaskCommentsSheet(isArabic: isAr, taskId: task.id),
    );
  }
}

class TaskImagePreview extends StatelessWidget {
  final String imageUrl;
  final bool isArabic;
  final double height;

  const TaskImagePreview({
    super.key,
    required this.imageUrl,
    required this.isArabic,
    required this.height,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: Image.network(
          imageUrl,
          fit: BoxFit.cover,
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return Container(
              color: TerraTheme.raisedSurfaceColor(context),
              alignment: Alignment.center,
              child: const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: TerraTheme.forest,
                ),
              ),
            );
          },
          errorBuilder: (context, error, stackTrace) => Container(
            color: TerraTheme.raisedSurfaceColor(context),
            alignment: Alignment.center,
            child: height <= 64
                ? const Icon(
                    Icons.broken_image_outlined,
                    color: TerraTheme.sage,
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.broken_image_outlined,
                        color: TerraTheme.sage,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        isArabic ? 'تعذر تحميل الصورة' : 'Image unavailable',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class TaskDetailsDialog extends StatelessWidget {
  final String title;
  final String description;
  final String authorName;
  final String timestamp;
  final String imageUrl;
  final bool isArabic;

  const TaskDetailsDialog({
    super.key,
    required this.title,
    required this.description,
    required this.authorName,
    required this.timestamp,
    required this.imageUrl,
    required this.isArabic,
  });

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520, maxHeight: 680),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        isArabic ? 'تفاصيل المهمة' : 'Task details',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: isArabic ? 'إغلاق' : 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                Row(
                  children: [
                    CircleAvatar(
                      radius: 17,
                      backgroundColor: TerraTheme.raisedSurfaceColor(context),
                      child: Icon(
                        Icons.person_outline_rounded,
                        color: TerraTheme.forest,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            authorName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            timestamp,
                            style: TextStyle(
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (title.isNotEmpty)
                          SelectableText(
                            title,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontSize: 18,
                              height: 1.4,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        if (description.isNotEmpty) ...[
                          if (title.isNotEmpty) const SizedBox(height: 8),
                          SelectableText(
                            description,
                            style: TextStyle(
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                              fontSize: 15,
                              height: 1.55,
                            ),
                          ),
                        ],
                        if (imageUrl.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          TaskImagePreview(
                            imageUrl: imageUrl,
                            isArabic: isArabic,
                            height: 240,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class TaskEditorDialog extends StatefulWidget {
  final bool isArabic;
  final String farmCode;
  final QueryDocumentSnapshot? task;

  const TaskEditorDialog({
    super.key,
    required this.isArabic,
    required this.farmCode,
    this.task,
  });

  @override
  State<TaskEditorDialog> createState() => _TaskEditorDialogState();
}

class _TaskEditorDialogState extends State<TaskEditorDialog> {
  final ImagePicker _imagePicker = ImagePicker();
  late final TextEditingController _textController;
  File? _selectedImage;
  String? _imageUrl;
  bool _removeImage = false;
  bool _saving = false;

  Map<String, dynamic> get _data =>
      widget.task?.data() as Map<String, dynamic>? ?? <String, dynamic>{};

  @override
  void initState() {
    super.initState();
    final title = (_data['title'] ?? _data['task_title'])?.toString().trim();
    final description = (_data['description'] ?? _data['task_description'])
        ?.toString()
        .trim();
    final existingText = _data['text']?.toString();
    _textController = TextEditingController(
      text: existingText?.isNotEmpty == true
          ? existingText!
          : [
              title,
              description,
            ].where((part) => part?.isNotEmpty == true).join('\n'),
    );
    _imageUrl = (_data['image_url'] ?? _data['imageUrl'])?.toString().trim();
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final pickedImage = await _imagePicker.pickImage(
        source: source,
        imageQuality: 85,
      );
      if (!mounted || pickedImage == null) return;
      setState(() {
        _selectedImage = File(pickedImage.path);
        _removeImage = false;
      });
    } catch (error) {
      if (!mounted) return;
      _showMessage(
        '${_label('تعذر اختيار الصورة', 'Could not select image')}: $error',
      );
    }
  }

  Future<void> _save() async {
    final text = _textController.text.trim();
    if (text.isEmpty || _saving) return;
    setState(() => _saving = true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      final payload = <String, dynamic>{
        'farm_code': widget.farmCode,
        'text': text,
        'author_id': user?.uid,
        'author_name': FarmSessionService.currentUserName,
        'likes': _data['likes'] ?? <String>[],
        'updated_at': FieldValue.serverTimestamp(),
      };
      if (_selectedImage != null) {
        final imageUrl = await const CloudinaryService().uploadImage(
          _selectedImage!,
        );
        if (imageUrl == null) {
          throw const FormatException('Image upload returned no image URL.');
        }
        if (!mounted) return;
        payload['image_url'] = imageUrl;
      } else if (_removeImage) {
        payload['image_url'] = FieldValue.delete();
        payload['imageUrl'] = FieldValue.delete();
      }
      final collection = FirebaseFirestore.instance.collection('farm_tasks');
      var notificationFailed = false;
      if (widget.task == null) {
        payload['created_at'] = FieldValue.serverTimestamp();
        final task = await collection.add(payload);
        try {
          await FarmNotificationService.notifyTaskCreated(
            farmCode: widget.farmCode,
            taskId: task.id,
            taskText: text,
            authorName: FarmSessionService.currentUserName,
          );
        } catch (error, stackTrace) {
          developer.log(
            'Task was saved but farm member notification failed.',
            name: 'HomeDashboardScreen',
            error: error,
            stackTrace: stackTrace,
          );
          notificationFailed = true;
        }
      } else {
        await collection.doc(widget.task!.id).update(payload);
      }
      if (mounted) Navigator.of(context).pop(notificationFailed);
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        _showMessage(
          '${_label('تعذر حفظ المهمة', 'Could not save task')}: $error',
        );
      }
    }
  }

  String _label(String ar, String en) => widget.isArabic ? ar : en;

  Widget _imageFallback() {
    return Container(
      height: 140,
      color: TerraTheme.raisedSurfaceColor(context),
      alignment: Alignment.center,
      child: Text(
        _label('تعذر تحميل الصورة', 'Image unavailable'),
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontSize: 12,
        ),
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 430, maxHeight: 560),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _label(
                        widget.task == null
                            ? 'إضافة مهمة جديدة'
                            : 'تعديل المهمة',
                        widget.task == null ? 'Add new task' : 'Edit task',
                      ),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _saving
                        ? null
                        : () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: _textController,
                        maxLines: 4,
                        autofocus: true,
                        decoration: InputDecoration(
                          hintText: _label(
                            'اكتب تفاصيل المهمة...',
                            'Describe the task...',
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _saving
                                  ? null
                                  : () => _pickImage(ImageSource.gallery),
                              icon: const Icon(Icons.photo_library_outlined),
                              label: Text(
                                _imageUrl?.isNotEmpty == true ||
                                        _selectedImage != null
                                    ? _label('تغيير الصورة', 'Change photo')
                                    : _label('إرفاق صورة', 'Attach photo'),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: _label('التقاط صورة', 'Take a photo'),
                            onPressed: _saving
                                ? null
                                : () => _pickImage(ImageSource.camera),
                            icon: const Icon(Icons.photo_camera_outlined),
                          ),
                        ],
                      ),
                      if (_selectedImage != null ||
                          _imageUrl?.isNotEmpty == true)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_selectedImage != null)
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.file(
                                    _selectedImage!,
                                    height: 140,
                                    fit: BoxFit.cover,
                                    errorBuilder:
                                        (context, error, stackTrace) =>
                                            _imageFallback(),
                                  ),
                                )
                              else
                                TaskImagePreview(
                                  imageUrl: _imageUrl!,
                                  isArabic: widget.isArabic,
                                  height: 140,
                                ),
                              Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: TextButton.icon(
                                  onPressed: _saving
                                      ? null
                                      : () => setState(() {
                                          _selectedImage = null;
                                          _imageUrl = null;
                                          _removeImage = true;
                                        }),
                                  icon: const Icon(Icons.delete_outline),
                                  label: Text(_label('إزالة الصورة', 'Remove')),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _saving
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: Text(_label('إلغاء', 'Cancel')),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(_label('حفظ', 'Save')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TaskCommentsSheet extends StatefulWidget {
  final bool isArabic;
  final String taskId;

  const TaskCommentsSheet({
    super.key,
    required this.isArabic,
    required this.taskId,
  });

  @override
  State<TaskCommentsSheet> createState() => _TaskCommentsSheetState();
}

class _TaskCommentsSheetState extends State<TaskCommentsSheet> {
  late final TextEditingController _controller;
  late final CollectionReference<Map<String, dynamic>> _comments;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
    _comments = FirebaseFirestore.instance
        .collection('farm_tasks')
        .doc(widget.taskId)
        .collection('comments');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    final user = FirebaseAuth.instance.currentUser;
    if (text.isEmpty || user == null || _sending) return;
    setState(() => _sending = true);
    try {
      await _comments.add({
        'text': text,
        'author_id': user.uid,
        'author_name': FarmSessionService.currentUserName,
        'created_at': FieldValue.serverTimestamp(),
      });
      if (mounted) {
        _controller.clear();
        setState(() => _sending = false);
      }
    } catch (error) {
      if (mounted) {
        setState(() => _sending = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${widget.isArabic ? 'تعذر إضافة التعليق' : 'Could not add comment'}: $error',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = widget.isArabic;
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * .65,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 10, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isAr ? 'التعليقات' : 'Comments',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _comments.orderBy('created_at').snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(
                      child: Text(
                        isAr
                            ? 'تعذر تحميل التعليقات'
                            : 'Unable to load comments',
                      ),
                    );
                  }
                  final docs = snapshot.data?.docs ?? [];
                  if (docs.isEmpty) {
                    return Center(
                      child: Text(isAr ? 'لا توجد تعليقات' : 'No comments'),
                    );
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: docs.length,
                    itemBuilder: (_, index) {
                      final item = docs[index].data();
                      final author = item['author_name']?.toString() ?? 'T';
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor: TerraTheme.sage,
                          child: Text(author.isEmpty ? 'T' : author[0]),
                        ),
                        title: Text(author),
                        subtitle: Text(item['text']?.toString() ?? ''),
                      );
                    },
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      enabled: !_sending,
                      decoration: InputDecoration(
                        hintText: isAr
                            ? 'اكتب تعليقاً...'
                            : 'Write a comment...',
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _sending ? null : _send,
                    icon: const Icon(
                      Icons.send_rounded,
                      color: TerraTheme.forest,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Custom Visual Components & Painters for TerraLogic Redesign
// ---------------------------------------------------------------------------

class _PlantCardLeavesPainter extends CustomPainter {
  const _PlantCardLeavesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // Subtle pale green wave on bottom-left
    final wavePaint = Paint()
      ..color = const Color(0xFFE8F4E9).withOpacity(0.55)
      ..style = PaintingStyle.fill;

    final wavePath = Path()
      ..moveTo(0, size.height * 0.55)
      ..quadraticBezierTo(
        size.width * 0.18,
        size.height * 0.68,
        size.width * 0.08,
        size.height,
      )
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(wavePath, wavePaint);

    final wavePaint2 = Paint()
      ..color = const Color(0xFFD6EBD8).withOpacity(0.35)
      ..style = PaintingStyle.fill;

    final wavePath2 = Path()
      ..moveTo(0, size.height * 0.72)
      ..quadraticBezierTo(
        size.width * 0.22,
        size.height * 0.85,
        size.width * 0.18,
        size.height,
      )
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(wavePath2, wavePaint2);

    // Decorative leafy branch on right side
    _drawLeafBranch(canvas, size);

    // Subtle small floating leaf on left side
    _drawSingleLeaf(
      canvas,
      Offset(size.width * 0.12, size.height * 0.38),
      radiusX: 7,
      radiusY: 14,
      rotation: 0.5,
      color: const Color(0xFF76B582).withOpacity(0.35),
    );
  }

  void _drawLeafBranch(Canvas canvas, Size size) {
    final leafPaint1 = Paint()
      ..color = const Color(0xFF5A9F6A).withOpacity(0.65)
      ..style = PaintingStyle.fill;
    final leafPaint2 = Paint()
      ..color = const Color(0xFF78B887).withOpacity(0.55)
      ..style = PaintingStyle.fill;
    final leafPaint3 = Paint()
      ..color = const Color(0xFF9FD4AB).withOpacity(0.50)
      ..style = PaintingStyle.fill;

    // Main top-right leaf
    _drawSingleLeaf(
      canvas,
      Offset(size.width - 14, size.height * 0.26),
      radiusX: 13,
      radiusY: 28,
      rotation: -0.65,
      color: const Color(0xFF529462).withOpacity(0.7),
    );

    // Second leaf
    _drawSingleLeaf(
      canvas,
      Offset(size.width - 24, size.height * 0.35),
      radiusX: 11,
      radiusY: 22,
      rotation: -0.95,
      color: leafPaint1.color,
    );

    // Third leaf
    _drawSingleLeaf(
      canvas,
      Offset(size.width - 8, size.height * 0.42),
      radiusX: 10,
      radiusY: 20,
      rotation: -0.4,
      color: leafPaint2.color,
    );

    // Fourth smaller leaf near edge
    _drawSingleLeaf(
      canvas,
      Offset(size.width - 22, size.height * 0.5),
      radiusX: 8,
      radiusY: 16,
      rotation: -1.1,
      color: leafPaint3.color,
    );
  }

  void _drawSingleLeaf(
    Canvas canvas,
    Offset center, {
    required double radiusX,
    required double radiusY,
    required double rotation,
    required Color color,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);

    final path = Path()
      ..moveTo(0, -radiusY)
      ..quadraticBezierTo(radiusX, 0, 0, radiusY)
      ..quadraticBezierTo(-radiusX, 0, 0, -radiusY)
      ..close();

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    canvas.drawPath(path, paint);

    // Center vein
    final veinPaint = Paint()
      ..color = Colors.white.withOpacity(0.3)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(0, -radiusY * 0.7),
      Offset(0, radiusY * 0.7),
      veinPaint,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PlantDiagnosisIllustration extends StatelessWidget {
  const _PlantDiagnosisIllustration();

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/home_plant_scan.jpeg',
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        developer.log(
          'Failed to load the Home plant diagnosis illustration',
          name: 'HomeDashboardScreen',
          error: error,
          stackTrace: stackTrace,
        );
        return const _PlantDiagnosisIllustrationFallback();
      },
    );
  }
}

class _PlantDiagnosisIllustrationFallback extends StatelessWidget {
  const _PlantDiagnosisIllustrationFallback();

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: Stack(
        alignment: Alignment.center,
        children: [
          const Positioned.fill(
            child: CustomPaint(painter: _PlantCardLeavesPainter()),
          ),
          Container(
            width: 96,
            height: 96,
            decoration: const BoxDecoration(
              color: Color(0xFFEAF3EC),
              shape: BoxShape.circle,
            ),
          ),
          Positioned(
            top: 5,
            right: 21,
            child: Transform.rotate(
              angle: .13,
              child: Container(
                width: 57,
                height: 88,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: TerraTheme.forest,
                  borderRadius: BorderRadius.circular(13),
                  boxShadow: [
                    BoxShadow(
                      color: TerraTheme.ink.withValues(alpha: .18),
                      blurRadius: 9,
                      offset: const Offset(2, 4),
                    ),
                  ],
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF9FCF9),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(
                        Icons.eco_rounded,
                        color: Color(0xFF5A9F6A),
                        size: 42,
                      ),
                      Positioned(
                        bottom: 4,
                        child: Icon(
                          Icons.circle,
                          color: TerraTheme.forest,
                          size: 7,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 5,
            left: 3,
            child: Container(
              width: 25,
              height: 25,
              decoration: const BoxDecoration(
                color: Color(0xFFF5E6C6),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.spa_rounded,
                color: TerraTheme.forest,
                size: 15,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AiAgricultureIllustration extends StatelessWidget {
  const _AiAgricultureIllustration();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 70,
      height: 70,
      child: ClipOval(
        child: ColoredBox(
          color: const Color(0xFFEAF3EC),
          child: Transform.scale(
            scale: 1.45,
            child: Image.asset(
              'assets/images/home_farm_badge.jpeg',
              width: 70,
              height: 70,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                developer.log(
                  'Failed to load the Home farm badge illustration',
                  name: 'HomeDashboardScreen',
                  error: error,
                  stackTrace: stackTrace,
                );
                return const _FarmBadgeIllustrationFallback();
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _FarmBadgeIllustrationFallback extends StatelessWidget {
  const _FarmBadgeIllustrationFallback();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 90,
      height: 90,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 82,
            height: 82,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFFEAF3EC),
            ),
          ),
          Positioned(
            bottom: 18,
            left: 13,
            right: 13,
            height: 34,
            child: CustomPaint(painter: _FarmFieldsPainter()),
          ),
          const Positioned(
            bottom: 19,
            child: Icon(
              Icons.agriculture_rounded,
              color: TerraTheme.forest,
              size: 38,
            ),
          ),
          const Positioned(
            top: 8,
            right: 10,
            child: Icon(Icons.eco_rounded, color: Color(0xFF70A878), size: 20),
          ),
        ],
      ),
    );
  }
}

class _FarmFieldsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF8FBB91)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final path = Path();
    path.moveTo(0, size.height);
    path.lineTo(0, size.height * .58);
    path.cubicTo(
      size.width * .28,
      size.height * .14,
      size.width * .43,
      size.height * .95,
      size.width * .67,
      size.height * .48,
    );
    path.cubicTo(
      size.width * .82,
      size.height * .16,
      size.width * .91,
      size.height * .34,
      size.width,
      size.height * .28,
    );
    path.lineTo(size.width, size.height);
    path.close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
