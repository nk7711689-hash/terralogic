import 'package:flutter/material.dart';
import 'package:terralogic/core/terra_theme.dart';
import 'package:terralogic/features/weather_climate/data/irrigation_weather_service.dart';
import 'package:terralogic/features/weather_climate/data/weather_location.dart';

class IrrigationAdviceCard extends StatefulWidget {
  const IrrigationAdviceCard({
    super.key,
    required this.isArabic,
    this.weatherService = const IrrigationWeatherService(),
  });

  final bool isArabic;
  final IrrigationWeatherService weatherService;

  @override
  State<IrrigationAdviceCard> createState() => _IrrigationAdviceCardState();
}

class _IrrigationAdviceCardState extends State<IrrigationAdviceCard> {
  static const _forest = Color(0xFF145C43);
  static const _paleGreen = Color(0xFFE8F4E9);

  String _locationKey = 'Amman';
  late Future<CurrentWeatherConditions> _weatherFuture;

  @override
  void initState() {
    super.initState();
    _weatherFuture = _fetchWeather();
  }

  Future<CurrentWeatherConditions> _fetchWeather() {
    final location = jordanWeatherLocations[_locationKey]!;
    return widget.weatherService.fetchCurrentWeather(
      latitude: location.latitude,
      longitude: location.longitude,
    );
  }

  void _reloadWeather() {
    setState(() => _weatherFuture = _fetchWeather());
  }

  void _selectLocation(String? locationKey) {
    if (locationKey == null || locationKey == _locationKey) return;
    setState(() {
      _locationKey = locationKey;
      _weatherFuture = _fetchWeather();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = widget.isArabic;
    final isDark = TerraTheme.isDark(context);
    final location = jordanWeatherLocations[_locationKey]!;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [TerraTheme.darkSurface, TerraTheme.darkRaisedSurface]
              : [Colors.white, const Color(0xFFF0F7F1)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: TerraTheme.borderColor(context)),
        boxShadow: [
          BoxShadow(
            color: _forest.withValues(alpha: 0.07),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: TerraTheme.raisedSurfaceColor(context),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.water_drop_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isArabic
                          ? 'إرشاد الري اليومي'
                          : 'Daily Irrigation Advice',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _locationKey,
                  isDense: true,
                  icon: Icon(
                    Icons.location_on_outlined,
                    color: Theme.of(context).colorScheme.primary,
                    size: 17,
                  ),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                  items: jordanWeatherLocations.entries.map((entry) {
                    return DropdownMenuItem(
                      value: entry.key,
                      child: Text(
                        isArabic ? entry.value.nameAr : entry.value.nameEn,
                      ),
                    );
                  }).toList(),
                  onChanged: _selectLocation,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          FutureBuilder<CurrentWeatherConditions>(
            future: _weatherFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LinearProgressIndicator(
                      minHeight: 3,
                      borderRadius: BorderRadius.circular(4),
                      color: Theme.of(context).colorScheme.primary,
                      backgroundColor: TerraTheme.raisedSurfaceColor(context),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isArabic
                          ? 'جارٍ تحميل بيانات الطقس في ${location.nameAr}...'
                          : 'Loading weather for ${location.nameEn}...',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  ],
                );
              }
              if (snapshot.hasError || !snapshot.hasData) {
                return Row(
                  children: [
                    Expanded(
                      child: Text(
                        isArabic
                            ? 'تعذر تحميل الطقس. تحقق من الاتصال وحاول مجدداً.'
                            : 'Weather could not be loaded. Check your connection and retry.',
                        style: TextStyle(
                          color: isDark
                              ? const Color(0xFFE7C784)
                              : const Color(0xFF805B20),
                          fontSize: 11.5,
                          height: 1.4,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: isArabic ? 'إعادة المحاولة' : 'Retry',
                      onPressed: _reloadWeather,
                      icon: Icon(
                        Icons.refresh_rounded,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ],
                );
              }

              final weather = snapshot.data!;
              final advice = IrrigationWeatherService.adviceFor(weather);
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark
                      ? TerraTheme.darkRaisedSurface
                      : _adviceBackground(advice.type),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      _adviceIcon(advice.type),
                      color: isDark
                          ? (advice.type == IrrigationAdviceType.dry ||
                                    advice.type == IrrigationAdviceType.moderate
                                ? TerraTheme.darkGreen
                                : const Color(0xFFFFC45C))
                          : _adviceColor(advice.type),
                      size: 20,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            advice.title(isArabic),
                            style: TextStyle(
                              color: isDark
                                  ? (advice.type == IrrigationAdviceType.dry ||
                                            advice.type ==
                                                IrrigationAdviceType.moderate
                                        ? TerraTheme.darkGreen
                                        : const Color(0xFFFFC45C))
                                  : _adviceColor(advice.type),
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            advice.message(isArabic),
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontSize: 11,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  static Color _adviceColor(IrrigationAdviceType type) {
    return switch (type) {
      IrrigationAdviceType.highWind => const Color(0xFF9A5A12),
      IrrigationAdviceType.hotDry ||
      IrrigationAdviceType.hot => const Color(0xFF9A5A12),
      IrrigationAdviceType.dry || IrrigationAdviceType.moderate => _forest,
    };
  }

  static Color _adviceBackground(IrrigationAdviceType type) {
    return switch (type) {
      IrrigationAdviceType.highWind ||
      IrrigationAdviceType.hotDry ||
      IrrigationAdviceType.hot => const Color(0xFFFFF5E5),
      IrrigationAdviceType.dry || IrrigationAdviceType.moderate => _paleGreen,
    };
  }

  static IconData _adviceIcon(IrrigationAdviceType type) {
    return switch (type) {
      IrrigationAdviceType.highWind => Icons.air_rounded,
      IrrigationAdviceType.hotDry ||
      IrrigationAdviceType.hot => Icons.wb_sunny_rounded,
      IrrigationAdviceType.dry => Icons.water_drop_rounded,
      IrrigationAdviceType.moderate => Icons.eco_rounded,
    };
  }
}
