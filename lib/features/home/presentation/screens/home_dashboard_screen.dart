import 'dart:developer' as developer;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:terralogic/core/farm_session_service.dart';
import 'package:terralogic/core/language_controller.dart';
import 'package:terralogic/core/notification_service.dart';
import 'package:terralogic/core/terra_theme.dart';
import 'package:terralogic/features/ai_plant_doctor/presentation/screens/plant_doctor_screen.dart';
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

  @override
  void initState() {
    super.initState();
    _loadMarketNews();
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
          drawer: widget.isGuest
              ? null
              : TerraDrawer(
                  isArabic: isAr,
                  onNavigateTab: widget.onNavigateTab,
                ),
          backgroundColor: const Color(0xFFF4F8F5),
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            centerTitle: true,
            titleSpacing: 0,
            automaticallyImplyLeading: false,
            leadingWidth: widget.isGuest ? (isAr ? 140 : 56) : 56,
            leading: widget.isGuest
                ? (isAr
                      ? _buildGuestLoginButton(context, isAr)
                      : _buildLanguageButton(isAr))
                : (isAr
                      ? _buildAvatarButton(profile, isAr)
                      : _buildLanguageButton(isAr)),
            title: Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const TerraLogoMark(size: 28),
                  const SizedBox(width: 5),
                  const Text(
                    'TerraLogic',
                    style: TextStyle(
                      color: Color(0xFF173D32),
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              if (widget.isGuest) ...[
                if (isAr)
                  _buildLanguageButton(isAr)
                else
                  _buildGuestLoginButton(context, isAr),
              ] else if (!widget.isGuest) ...[
                if (isAr) _buildLanguageButton(isAr),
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
                          icon: const Icon(
                            Icons.notifications_none_rounded,
                            color: Color(0xFF145C43),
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
            radius: 17,
            backgroundColor: TerraTheme.sage.withValues(alpha: .4),
            child: hasPhoto
                ? ClipOval(
                    child: Image.network(
                      photoUrl!.trim(),
                      width: 34,
                      height: 34,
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

  Widget _buildGuestLoginButton(BuildContext context, bool isAr) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 12, top: 8, bottom: 8),
      child: Material(
        color: const Color(0xFF145C43),
        borderRadius: BorderRadius.circular(22),
        elevation: 0,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const LoginScreen()),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  isAr ? 'تسجيل الدخول' : 'Log in',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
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
              color: const Color(0xFF145C43).withOpacity(0.35),
              width: 1.2,
            ),
          ),
          child: const Icon(
            Icons.language_rounded,
            color: Color(0xFF145C43),
            size: 19,
          ),
        ),
      ),
    );
  }

  Widget _buildGuestHome(bool isAr) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        _buildOverviewCards(isAr),
        const SizedBox(height: 14),
        _buildFarmOnboardingCard(isAr),
        const SizedBox(height: 14),
        _buildHomeMarketSection(isAr),
      ],
    );
  }

  Widget _buildOverviewCards(bool isAr) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: const Color(0xFFE6EEE8)),
        boxShadow: [
          BoxShadow(
            color: TerraTheme.forest.withValues(alpha: .06),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(21),
        child: Stack(
          children: [
            const Positioned.fill(
              child: CustomPaint(painter: _PlantCardLeavesPainter()),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
              child: Column(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: const BoxDecoration(
                      color: Color(0xFFE8F4E9),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.camera_alt_rounded,
                      color: TerraTheme.forest,
                      size: 20,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    isAr ? 'شخّص نبتتك بسهولة' : 'Diagnose your plant easily',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: TerraTheme.ink,
                    ),
                  ),
                  Text(
                    isAr
                        ? 'التقط صورة للنبات واحصل على التشخيص والعلاج'
                        : 'Take a photo of your plant for diagnosis and treatment',
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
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
                            : 'Photo plant and start diagnosis',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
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
        color: Colors.white,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: const Color(0xFFE6EEE8)),
        boxShadow: [
          BoxShadow(
            color: TerraTheme.forest.withValues(alpha: .05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(21),
        child: Stack(
          children: [
            const Positioned.fill(
              child: CustomPaint(painter: _PlantCardLeavesPainter()),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: const BoxDecoration(
                          color: Color(0xFFE8F4E9),
                          shape: BoxShape.circle,
                        ),
                        child: const FittedBox(
                          child: _AiAgricultureIllustration(),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isAr
                                  ? 'أدر مزرعتك ومواردك بذكاء'
                                  : 'Manage your farm and resources smartly',
                              style: const TextStyle(
                                color: TerraTheme.ink,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              isAr
                                  ? 'أنشئ مزرعتك أو سجّل الدخول للانضمام'
                                  : 'Create a farm or sign in to join one',
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 42,
                    child: ElevatedButton.icon(
                      onPressed: _startFarmCreation,
                      icon: const Icon(Icons.add_business_rounded, size: 18),
                      label: Text(
                        isAr ? 'إنشاء مزرعة جديدة' : 'Create a new farm',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                  SizedBox(
                    height: 42,
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const LoginScreen()),
                      ),
                      icon: const Icon(Icons.login_rounded, size: 18),
                      label: Text(
                        isAr ? 'الدخول إلى مزرعة' : 'Sign in to a farm',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        foregroundColor: TerraTheme.forest,
                        side: BorderSide(
                          color: TerraTheme.forest.withValues(alpha: .5),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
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
                style: const TextStyle(
                  color: TerraTheme.ink,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            TextButton(
              onPressed: () => _openMarketNews(),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 6),
              ),
              child: Text(
                isAr ? 'عرض الكل' : 'See all',
                style: const TextStyle(
                  color: TerraTheme.forest,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        if (_isMarketOffline && _marketNews.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              isAr
                  ? 'تعرض آخر الأخبار المحفوظة دون اتصال'
                  : 'Showing the latest cached news while offline',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
            ),
          ),
        if (_isMarketLoading)
          const SizedBox(
            height: 92,
            child: Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: TerraTheme.forest,
              ),
            ),
          )
        else if (_marketNews.isEmpty)
          Container(
            height: 82,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: TerraTheme.line),
            ),
            child: Text(
              isAr
                  ? (_isMarketOffline
                        ? 'لا توجد أخبار محفوظة للعرض دون اتصال'
                        : 'لا توجد أخبار سوق حالياً')
                  : (_isMarketOffline
                        ? 'No cached news is available offline'
                        : 'No market news available right now'),
              style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
            ),
          )
        else
          SizedBox(
            height: 202,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _marketNews.length,
              separatorBuilder: (_, _) => const SizedBox(width: 9),
              itemBuilder: (context, index) =>
                  _buildHomeMarketCard(_marketNews[index], isAr),
            ),
          ),
      ],
    );
  }

  Widget _buildHomeMarketCard(Map<String, String> item, bool isAr) {
    final title = item['title']?.trim() ?? '';
    final source = item['source']?.trim() ?? '';
    final imageUrl = item['image_url']?.trim() ?? '';
    final price = item['price']?.trim();

    return InkWell(
      onTap: () => _openMarketNews(selectedArticle: item),
      onLongPress: () => _copyMarketHeadline(title, source, isAr),
      borderRadius: BorderRadius.circular(15),
      child: Container(
        width: 204,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: const Color(0xFFE6EEE8)),
          boxShadow: [
            BoxShadow(
              color: TerraTheme.ink.withValues(alpha: .04),
              blurRadius: 7,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: imageUrl.isEmpty
                  ? _homeMarketImageFallback()
                  : Image.network(
                      imageUrl,
                      headers: MarketService.imageRequestHeaders,
                      height: 78,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        developer.log(
                          'Failed to load market article image for "$title" '
                          '($imageUrl)',
                          name: 'HomeDashboardScreen',
                          error: error,
                          stackTrace: stackTrace,
                        );
                        return _homeMarketImageFallback();
                      },
                    ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: Text(
                title,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: TerraTheme.ink,
                  fontSize: 15,
                  height: 1.25,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (price != null && price.isNotEmpty)
              Text(
                price,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: TerraTheme.forest,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              )
            else
              Text(
                source.isEmpty
                    ? (isAr ? 'السعر غير متوفر' : 'Price unavailable')
                    : source,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
              ),
          ],
        ),
      ),
    );
  }

  Widget _homeMarketImageFallback() => Container(
    height: 78,
    color: const Color(0xFFE8F4E9),
    alignment: Alignment.center,
    child: const Icon(
      Icons.article_outlined,
      color: TerraTheme.forest,
      size: 30,
    ),
  );

  Widget _buildSectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFF145C43), size: 19),
        const SizedBox(width: 7),
        Text(
          title,
          style: const TextStyle(
            color: Color(0xFF173D32),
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
                    width: 236,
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
        color: TerraTheme.paper.withValues(alpha: .72),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: TerraTheme.line),
      ),
      child: Column(
        children: [
          const Icon(Icons.task_alt_rounded, color: TerraTheme.sage, size: 32),
          const SizedBox(height: 8),
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: TerraTheme.ink,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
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

    return Card(
      margin: EdgeInsets.zero,
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: .06),
      color: TerraTheme.paper,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: TerraTheme.line.withValues(alpha: .8)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 17,
                  backgroundColor: TerraTheme.sage.withValues(alpha: .45),
                  child: Text(
                    (data['author_name']?.toString().trim().isNotEmpty ?? false)
                        ? data['author_name'].toString().trim()[0].toUpperCase()
                        : 'T',
                    style: const TextStyle(
                      color: TerraTheme.forest,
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
                        (data['author_name']?.toString().trim().isNotEmpty ??
                                false)
                            ? data['author_name'].toString().trim()
                            : (isAr ? 'مستخدم' : 'User'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        _formatDate(date, isAr),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.grey.shade600,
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
            const SizedBox(height: 5),
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15,
                height: 1.35,
                color: TerraTheme.ink,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (description.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.grey.shade700,
                  fontSize: 13,
                  height: 1.3,
                ),
              ),
            ],
            const SizedBox(height: 5),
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
                            : TerraTheme.mist,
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
                              color: Colors.grey.shade700,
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
                        color: TerraTheme.mist,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.mode_comment_outlined,
                            size: 17,
                            color: TerraTheme.blue,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            isAr ? 'تعليقات' : 'Comments',
                            style: TextStyle(
                              color: Colors.grey.shade700,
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
    await showDialog(
      context: context,
      builder: (_) => TaskEditorDialog(
        isArabic: widget.isArabic,
        farmCode: _farmCode,
        task: doc,
      ),
    );
  }

  Future<void> _showComments(QueryDocumentSnapshot task, bool isAr) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: TerraTheme.paper,
      builder: (_) => TaskCommentsSheet(isArabic: isAr, taskId: task.id),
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
  late final TextEditingController _textController;
  bool _saving = false;

  Map<String, dynamic> get _data =>
      widget.task?.data() as Map<String, dynamic>? ?? <String, dynamic>{};

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(
      text: _data['text']?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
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
      final collection = FirebaseFirestore.instance.collection('farm_tasks');
      if (widget.task == null) {
        payload['created_at'] = FieldValue.serverTimestamp();
        await collection.add(payload);
      } else {
        await collection.doc(widget.task!.id).update(payload);
      }
      if (mounted) Navigator.of(context).pop();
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

class _AiAgricultureIllustration extends StatelessWidget {
  const _AiAgricultureIllustration();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 105,
      height: 140,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Background soft aura
          Positioned(
            top: 15,
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFE8F4E9).withOpacity(0.65),
              ),
            ),
          ),
          // Head silhouette with gear
          Positioned(
            top: 10,
            left: 10,
            child: SizedBox(
              width: 72,
              height: 72,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(
                    size: const Size(68, 68),
                    painter: _HeadProfilePainter(),
                  ),
                  const Positioned(
                    top: 16,
                    left: 20,
                    child: Icon(
                      Icons.settings_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Sparkle stars
          const Positioned(
            top: 2,
            right: 8,
            child: Icon(
              Icons.auto_awesome_rounded,
              color: Color(0xFF7FA37C),
              size: 18,
            ),
          ),
          // Sprouting plant in globe pot
          Positioned(
            bottom: 0,
            child: SizedBox(
              width: 66,
              height: 70,
              child: Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  Positioned(
                    bottom: 24,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Transform.rotate(
                          angle: -0.3,
                          child: const Icon(
                            Icons.eco_rounded,
                            color: Color(0xFF2E8A59),
                            size: 26,
                          ),
                        ),
                        Transform.translate(
                          offset: const Offset(-8, -4),
                          child: Transform.rotate(
                            angle: 0.35,
                            child: const Icon(
                              Icons.eco_rounded,
                              color: Color(0xFF389F67),
                              size: 22,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 44,
                    height: 38,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(22),
                        top: Radius.circular(8),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF145C43).withOpacity(0.18),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                      border: Border.all(
                        color: const Color(0xFFD6E3DA),
                        width: 1.2,
                      ),
                    ),
                    child: CustomPaint(painter: _GlobeLinesPainter()),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeadProfilePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF145C43)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final path = Path();
    path.moveTo(size.width * 0.25, size.height * 0.90);
    path.cubicTo(
      size.width * 0.05,
      size.height * 0.75,
      size.width * 0.05,
      size.height * 0.25,
      size.width * 0.38,
      size.height * 0.08,
    );
    path.cubicTo(
      size.width * 0.65,
      size.height * 0.08,
      size.width * 0.85,
      size.height * 0.20,
      size.width * 0.85,
      size.height * 0.36,
    );
    path.lineTo(size.width * 0.94, size.height * 0.48);
    path.lineTo(size.width * 0.84, size.height * 0.52);
    path.quadraticBezierTo(
      size.width * 0.88,
      size.height * 0.62,
      size.width * 0.80,
      size.height * 0.70,
    );
    path.quadraticBezierTo(
      size.width * 0.65,
      size.height * 0.82,
      size.width * 0.55,
      size.height * 0.92,
    );
    path.close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _GlobeLinesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF9EBFAD).withOpacity(0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final path = Path()
      ..moveTo(2, size.height * 0.45)
      ..quadraticBezierTo(
        size.width * 0.5,
        size.height * 0.70,
        size.width - 2,
        size.height * 0.45,
      );
    canvas.drawPath(path, paint);

    final arcRect = Rect.fromCenter(
      center: Offset(size.width * 0.5, size.height * 0.5),
      width: size.width * 0.5,
      height: size.height * 0.8,
    );
    canvas.drawArc(arcRect, 0, 3.14159, false, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
