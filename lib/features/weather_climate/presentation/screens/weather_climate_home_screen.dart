import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:terralogic/core/farm_session_service.dart';
import 'package:terralogic/core/notification_service.dart';
import 'package:terralogic/core/terra_theme.dart';
import 'package:terralogic/features/weather_climate/data/weather_service.dart';
import 'package:terralogic/features/weather_climate/data/irrigation_weather_service.dart';
import 'package:terralogic/features/weather_climate/data/weather_location.dart';

class WeatherClimateHomeScreen extends StatefulWidget {
  final bool isArabic;
  const WeatherClimateHomeScreen({super.key, this.isArabic = true});

  @override
  State<WeatherClimateHomeScreen> createState() =>
      _WeatherClimateHomeScreenState();
}

class _WeatherClimateHomeScreenState extends State<WeatherClimateHomeScreen> {
  final WeatherService _weatherService = WeatherService();
  Map<String, dynamic>? weatherData;
  Map<String, dynamic>? forecastData;
  bool isLoading = true;
  bool _weatherLoadFailed = false;

  String selectedCityKey = "Amman";
  double currentLat = 31.95;
  double currentLon = 35.91;
  List<FlSpot> tempSpots = [];
  List<FlSpot> humiditySpots = [];
  List<FlSpot> windSpots = [];
  List<DateTime> forecastDates = [];

  @override
  void initState() {
    super.initState();
    _loadWeatherData();
    _loadWeatherAlerts();
  }

  Future<void> _loadWeatherAlerts() async {
    final farmCode = FarmSessionService.currentFarmCode;
    if (farmCode.isEmpty) return;

    final location = jordanWeatherLocations[selectedCityKey]!;
    try {
      final forecasts = await const IrrigationWeatherService()
          .fetchAgriculturalForecast(
            latitude: currentLat,
            longitude: currentLon,
          );
      await FarmNotificationService.sendWeatherForecastAlerts(
        forecasts: forecasts,
        cityNameArabic: location.nameAr,
        cityNameEnglish: location.nameEn,
        farmCode: farmCode,
      );
    } catch (error) {
      debugPrint('Could not generate weather notifications: $error');
    }
  }

  Future<void> _loadWeatherData() async {
    setState(() {
      isLoading = true;
      _weatherLoadFailed = false;
    });

    try {
      final currentData = await _weatherService.fetchCurrentWeather(
        currentLat,
        currentLon,
      );
      final fData = await _weatherService.fetchWeatherForecast(
        currentLat,
        currentLon,
      );

      List<dynamic> list = fData['list'];
      List<FlSpot> tSpots = [];
      List<FlSpot> hSpots = [];
      List<FlSpot> wSpots = [];
      List<DateTime> dates = [];

      for (int i = 0; i < 7; i++) {
        if (i * 8 < list.length) {
          var item = list[i * 8];
          final date =
              DateTime.tryParse(item['dt_txt']?.toString() ?? '') ??
              DateTime.now().add(Duration(days: i));
          dates.add(date);
          tSpots.add(
            FlSpot(i.toDouble(), double.parse(item['main']['temp'].toString())),
          );
          hSpots.add(
            FlSpot(
              i.toDouble(),
              double.parse(item['main']['humidity'].toString()),
            ),
          );
          wSpots.add(
            FlSpot(
              i.toDouble(),
              double.parse(item['wind']['speed'].toString()),
            ),
          );
        }
      }

      if (mounted) {
        setState(() {
          weatherData = currentData;
          forecastData = fData;
          tempSpots = tSpots;
          humiditySpots = hSpots;
          windSpots = wSpots;
          forecastDates = dates;
          isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          isLoading = false;
          _weatherLoadFailed = true;
          weatherData = null;
          forecastData = null;
          tempSpots = [];
          humiditySpots = [];
          windSpots = [];
          forecastDates = [];
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAr = widget.isArabic;
    final theme = Theme.of(context);
    String cityName = isAr
        ? jordanWeatherLocations[selectedCityKey]!.nameAr
        : jordanWeatherLocations[selectedCityKey]!.nameEn;

    final currentConditions = weatherData?['weather'];
    final weatherDescription =
        currentConditions is List && currentConditions.isNotEmpty
        ? currentConditions.first['description']?.toString()
        : null;
    final mainConditions = weatherData?['main'];
    final temp = _formatTemperature(
      mainConditions is Map ? mainConditions['temp'] : null,
    );
    final highTemp = _formatTemperature(
      mainConditions is Map ? mainConditions['temp_max'] : null,
    );
    final lowTemp = _formatTemperature(
      mainConditions is Map ? mainConditions['temp_min'] : null,
    );
    final humidityValue = mainConditions is Map
        ? mainConditions['humidity']
        : null;
    final humidity = humidityValue is num ? '$humidityValue%' : '--';
    final windConditions = weatherData?['wind'];
    final windValue = windConditions is Map ? windConditions['speed'] : null;
    final windSpeed = windValue is num
        ? '${windValue.toStringAsFixed(1)} ${isAr ? 'م/ث' : 'm/s'}'
        : '--';
    final rainForecast = _rainForecastSummary();
    final rainSummary = rainForecast.hasData
        ? '${rainForecast.rainfallMm.toStringAsFixed(1)} ${isAr ? 'مم' : 'mm'} · ${(rainForecast.maxProbability.clamp(0, 1) * 100).round()}%'
        : '--';
    final chartSpots = tempSpots;
    final chartValues = chartSpots.map((spot) => spot.y).toList();
    final chartMin = chartValues.isEmpty
        ? 0.0
        : chartValues.reduce((a, b) => a < b ? a : b);
    final chartMax = chartValues.isEmpty
        ? 30.0
        : chartValues.reduce((a, b) => a > b ? a : b);
    final chartPadding = ((chartMax - chartMin) * 0.15)
        .clamp(1.0, 10.0)
        .toDouble();
    final chartMinY = chartMin - chartPadding;
    final chartMaxY = chartMax + chartPadding;
    final chartMaxX = forecastDates.length > 1
        ? (forecastDates.length - 1).toDouble()
        : 6.0;

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: TerraTheme.pageBackground(context),
        appBar: AppBar(
          title: Text(
            isAr ? "الطقس والإرشاد الزراعي" : "Weather & Guidance",
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          actions: [
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: TerraTheme.borderColor(context)),
              ),
              child: DropdownButton<String>(
                value: selectedCityKey,
                underline: const SizedBox(),
                icon: Icon(
                  Icons.location_on_outlined,
                  color: theme.colorScheme.primary,
                  size: 16,
                ),
                items: jordanWeatherLocations.entries.map((entry) {
                  return DropdownMenuItem<String>(
                    value: entry.key,
                    child: Text(
                      isAr ? entry.value.nameAr : entry.value.nameEn,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  );
                }).toList(),
                onChanged: (String? newKey) {
                  if (newKey != null) {
                    setState(() {
                      selectedCityKey = newKey;
                      currentLat = jordanWeatherLocations[newKey]!.latitude;
                      currentLon = jordanWeatherLocations[newKey]!.longitude;
                    });
                    _loadWeatherData();
                    _loadWeatherAlerts();
                  }
                },
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: isLoading
            ? Center(
                child: CircularProgressIndicator(
                  color: theme.colorScheme.primary,
                ),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
                children: [
                  // 1. كرت الطقس الرئيسي
                  Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xFF176B43),
                          Color(0xFF14532D),
                          Color(0xFF173F32),
                        ],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: TerraTheme.forest.withValues(alpha: 0.2),
                          blurRadius: 18,
                          offset: const Offset(0, 7),
                        ),
                      ],
                    ),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _WeatherBackdropPainter(),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          isAr
                                              ? "طقس محافظة $cityName"
                                              : "$cityName Province Weather",
                                          style: TextStyle(
                                            color: Colors.green.shade100,
                                            fontSize: 13,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          weatherDescription?.isNotEmpty == true
                                              ? weatherDescription!
                                              : (isAr
                                                    ? 'الحالة غير متاحة'
                                                    : 'Condition unavailable'),
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          temp,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 46,
                                            height: 1.05,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          isAr
                                              ? 'العظمى $highTemp  •  الصغرى $lowTemp'
                                              : 'High $highTemp  •  Low $lowTemp',
                                          style: TextStyle(
                                            color: Colors.white.withValues(
                                              alpha: 0.84,
                                            ),
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Padding(
                                    padding: EdgeInsets.only(top: 14),
                                    child: Icon(
                                      Icons.wb_sunny_rounded,
                                      color: Color(0xFFFFD66B),
                                      size: 58,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 18),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 11,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.1),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceAround,
                                  children: [
                                    _buildWeatherMetric(
                                      Icons.water_drop_outlined,
                                      isAr ? "الرطوبة" : "Humidity",
                                      humidity,
                                    ),
                                    _weatherMetricDivider(),
                                    _buildWeatherMetric(
                                      Icons.air_rounded,
                                      isAr ? "الرياح" : "Wind",
                                      windSpeed,
                                    ),
                                    _weatherMetricDivider(),
                                    _buildWeatherMetric(
                                      Icons.cloud_queue_rounded,
                                      isAr ? "الأمطار" : "Rain",
                                      rainSummary,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),

                  // 2. كرت المنحنى البياني لتوقعات الأسبوع
                  Card(
                    elevation: 1,
                    shadowColor: TerraTheme.ink.withValues(alpha: 0.07),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: TerraTheme.borderColor(context)),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                isAr
                                    ? '📊 درجات الحرارة خلال الأسبوع'
                                    : '📊 Weekly temperatures',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                              Text(
                                isAr ? '°م' : '°C',
                                style: const TextStyle(
                                  color: TerraTheme.olive,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 184,
                            child: LineChart(
                              LineChartData(
                                gridData: FlGridData(
                                  show: true,
                                  drawVerticalLine: false,
                                  getDrawingHorizontalLine: (value) => FlLine(
                                    color: TerraTheme.borderColor(
                                      context,
                                    ).withValues(alpha: 0.62),
                                    strokeWidth: 1,
                                  ),
                                ),
                                titlesData: FlTitlesData(
                                  rightTitles: const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false),
                                  ),
                                  topTitles: const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false),
                                  ),
                                  leftTitles: AxisTitles(
                                    axisNameWidget: Text(
                                      isAr ? '°م' : '°C',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color:
                                            theme.colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                    sideTitles: SideTitles(
                                      showTitles: true,
                                      reservedSize: 38,
                                      interval: ((chartMaxY - chartMinY) / 4)
                                          .clamp(1.0, double.infinity)
                                          .toDouble(),
                                      getTitlesWidget: (value, meta) => Text(
                                        value.toStringAsFixed(0),
                                        style: TextStyle(
                                          fontSize: 9,
                                          color: theme
                                              .colorScheme
                                              .onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ),
                                  bottomTitles: AxisTitles(
                                    sideTitles: SideTitles(
                                      showTitles: true,
                                      interval: 1,
                                      reservedSize: 34,
                                      getTitlesWidget: (value, meta) {
                                        int idx = value.toInt();
                                        if (idx >= 0 &&
                                            idx < forecastDates.length) {
                                          final date = forecastDates[idx];
                                          return Padding(
                                            padding: const EdgeInsets.only(
                                              top: 6.0,
                                            ),
                                            child: Text(
                                              '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}',
                                              style: TextStyle(
                                                fontSize: 10,
                                                color: theme
                                                    .colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                            ),
                                          );
                                        }
                                        return const Text('');
                                      },
                                    ),
                                  ),
                                ),
                                borderData: FlBorderData(show: false),
                                clipData: const FlClipData.all(),
                                minX: 0,
                                maxX: chartMaxX,
                                minY: chartMinY,
                                maxY: chartMaxY,
                                lineBarsData: [
                                  LineChartBarData(
                                    spots: chartSpots,
                                    isCurved: true,
                                    color: TerraTheme.olive,
                                    barWidth: 3,
                                    dotData: FlDotData(
                                      show: true,
                                      getDotPainter:
                                          (spot, percent, bar, index) =>
                                              FlDotCirclePainter(
                                                radius: 3.5,
                                                color: Colors.white,
                                                strokeWidth: 2,
                                                strokeColor: TerraTheme.olive,
                                              ),
                                    ),
                                    belowBarData: BarAreaData(
                                      show: true,
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          TerraTheme.olive.withValues(
                                            alpha: 0.24,
                                          ),
                                          TerraTheme.olive.withValues(
                                            alpha: 0.015,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                                showingTooltipIndicators: _temperatureLabels(
                                  chartSpots,
                                ),
                                lineTouchData: LineTouchData(
                                  enabled: false,
                                  touchTooltipData: LineTouchTooltipData(
                                    getTooltipColor: (_) => Colors.transparent,
                                    tooltipPadding: EdgeInsets.zero,
                                    tooltipMargin: 7,
                                    getTooltipItems: (spots) => spots
                                        .map(
                                          (spot) => LineTooltipItem(
                                            '${spot.y.toStringAsFixed(0)}°',
                                            const TextStyle(
                                              color: TerraTheme.forest,
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        )
                                        .toList(),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  _buildDailyWeatherGuidance(isAr),
                ],
              ),
      ),
    );
  }

  Widget _buildWeatherMetric(IconData icon, String label, String value) {
    return Column(
      children: [
        Icon(icon, color: Colors.white, size: 18),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
        Text(
          label,
          style: TextStyle(color: Colors.green.shade100, fontSize: 10),
        ),
      ],
    );
  }

  Widget _weatherMetricDivider() => Container(
    width: 1,
    height: 28,
    color: Colors.white.withValues(alpha: 0.24),
  );

  Widget _buildDailyWeatherGuidance(bool isAr) {
    final isDark = TerraTheme.isDark(context);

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
            color: Colors.black.withValues(alpha: isDark ? 0.14 : 0.07),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (weatherData == null || _weatherLoadFailed)
            Row(
              children: [
                const Icon(Icons.cloud_off_rounded, color: Color(0xFF9A6A20)),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    isAr
                        ? 'تعذر تحميل بيانات الطقس. تحقق من الاتصال وحاول مجدداً.'
                        : 'Weather could not be loaded. Check your connection and retry.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: isLoading ? null : _loadWeatherData,
                  child: Text(isAr ? 'إعادة المحاولة' : 'Retry'),
                ),
              ],
            )
          else
            _buildGuidanceDetails(isAr),
        ],
      ),
    );
  }

  ({bool hasData, double rainfallMm, double maxProbability})
  _rainForecastSummary() {
    final rawForecast = forecastData?['list'];
    if (rawForecast is! List) {
      return (hasData: false, rainfallMm: 0, maxProbability: 0);
    }

    var rainfallMm = 0.0;
    var maxProbability = 0.0;
    var hasData = false;
    for (final entry in rawForecast.whereType<Map<String, dynamic>>().take(8)) {
      final probability = _readWeatherNumber(entry['pop'])?.toDouble();
      if (probability != null) {
        hasData = true;
        if (probability > maxProbability) maxProbability = probability;
      }

      final rain = entry['rain'];
      if (rain is Map) {
        final amount = _readWeatherNumber(rain['3h'])?.toDouble();
        if (amount != null) {
          hasData = true;
          rainfallMm += amount;
        }
      }
    }

    return (
      hasData: hasData,
      rainfallMm: rainfallMm,
      maxProbability: maxProbability,
    );
  }

  Widget _buildGuidanceDetails(bool isAr) {
    const forest = Color(0xFF134E26);
    final isDark = TerraTheme.isDark(context);
    final currentMain = weatherData?['main'];
    final currentWind = weatherData?['wind'];
    final currentTemperature = currentMain is Map
        ? _readWeatherNumber(currentMain['temp'])
        : null;
    final currentHumidity = currentMain is Map
        ? _readWeatherNumber(currentMain['humidity'])
        : null;
    final currentWindMs = currentWind is Map
        ? _readWeatherNumber(currentWind['speed'])?.toDouble()
        : null;
    final currentWindKmh = currentWindMs == null ? null : currentWindMs * 3.6;
    final rawForecast = forecastData?['list'];
    final forecastEntries = rawForecast is List
        ? rawForecast.whereType<Map<String, dynamic>>().take(8).toList()
        : <Map<String, dynamic>>[];

    final rainForecast = _rainForecastSummary();
    double? forecastMinimum;
    double? forecastMaximum;
    var forecastWindKmh = 0.0;
    for (final entry in forecastEntries) {
      final forecastMain = entry['main'];
      if (forecastMain is Map) {
        final minimum = _readWeatherNumber(
          forecastMain['temp_min'],
        )?.toDouble();
        final maximum = _readWeatherNumber(
          forecastMain['temp_max'],
        )?.toDouble();
        if (minimum != null &&
            (forecastMinimum == null || minimum < forecastMinimum)) {
          forecastMinimum = minimum;
        }
        if (maximum != null &&
            (forecastMaximum == null || maximum > forecastMaximum)) {
          forecastMaximum = maximum;
        }
      }

      final forecastWind = entry['wind'];
      final forecastWindMs = forecastWind is Map
          ? _readWeatherNumber(forecastWind['speed'])?.toDouble()
          : null;
      final windSpeed = forecastWindMs == null ? null : forecastWindMs * 3.6;
      if (windSpeed != null && windSpeed > forecastWindKmh) {
        forecastWindKmh = windSpeed;
      }
    }

    final isFrostRisk =
        (currentTemperature != null && currentTemperature <= 2) ||
        (forecastMinimum != null && forecastMinimum <= 2);
    final isRainExpected =
        rainForecast.hasData &&
        (rainForecast.rainfallMm >= 1 || rainForecast.maxProbability >= 0.6);
    final windKmh = [
      if (currentWindKmh != null) currentWindKmh,
      forecastWindKmh,
    ].reduce((first, second) => first > second ? first : second);
    final isWindy = windKmh >= 25;
    final isHot =
        (currentTemperature != null && currentTemperature >= 32) ||
        (forecastMaximum != null && forecastMaximum >= 35);
    final isDry = currentHumidity != null && currentHumidity <= 30;

    final status = isFrostRisk
        ? (isAr ? 'احتمال صقيع' : 'Frost risk')
        : isRainExpected
        ? (isAr ? 'أجّل الري' : 'Delay irrigation')
        : isWindy
        ? (isAr ? 'الرياح قوية' : 'Strong winds')
        : isHot
        ? (isAr ? 'الطقس حار' : 'Hot weather')
        : isDry
        ? (isAr ? 'الرطوبة منخفضة' : 'Low humidity')
        : (isAr ? 'توصيات مناسبة' : 'Conditions are suitable');
    final hasAdvisory =
        isFrostRisk || isRainExpected || isWindy || isHot || isDry;
    final statusColor = hasAdvisory
        ? (isDark ? const Color(0xFFFFC45C) : const Color(0xFF9A6A20))
        : (isDark ? TerraTheme.darkGreen : forest);
    final statusBackground = hasAdvisory
        ? (isDark ? const Color(0xFF3B3020) : const Color(0xFFFFF3DB))
        : (isDark ? const Color(0xFF24382A) : const Color(0xFFE8F4E9));
    final statusIcon = isFrostRisk
        ? Icons.ac_unit_rounded
        : isRainExpected
        ? Icons.water_drop_rounded
        : isWindy
        ? Icons.air_rounded
        : isHot
        ? Icons.wb_sunny_rounded
        : isDry
        ? Icons.opacity_rounded
        : Icons.check_circle_rounded;

    final adviceMessage = isFrostRisk
        ? (isAr
              ? 'صقيع محتمل؛ احمِ النباتات الحساسة وتجنب الري أثناء التجمد.'
              : 'Frost is possible; protect sensitive plants and avoid watering while temperatures are freezing.')
        : isRainExpected
        ? (isAr
              ? 'متوقع ${rainForecast.rainfallMm.toStringAsFixed(1)} مم من المطر؛ افحص التربة وأجّل الري إذا كانت رطبة.'
              : '${rainForecast.rainfallMm.toStringAsFixed(1)} mm of rain is forecast; check the soil and delay irrigation if it is wet.')
        : isWindy
        ? (isAr
              ? 'تجنب الري بالرش مع الرياح؛ استخدم التنقيط عند الحاجة.'
              : 'Avoid sprinklers in strong winds; use drip irrigation if needed.')
        : isHot
        ? (isAr
              ? 'افحص رطوبة التربة واسقِ صباحاً عند الحاجة لتقليل التبخر.'
              : 'Check soil moisture and water in the morning if needed to reduce evaporation.')
        : isDry
        ? (isAr
              ? 'راقب رطوبة التربة واسقِ فقط عند الحاجة.'
              : 'Monitor soil moisture and water only when needed.')
        : (isAr
              ? 'افحص رطوبة التربة واسقِ صباحاً عند الحاجة؛ لا تظهر حاجة ملحّة من الطقس وحده.'
              : 'Check soil moisture and water in the morning if needed; weather alone shows no urgent need.');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: statusBackground,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(statusIcon, color: statusColor, size: 17),
              const SizedBox(width: 6),
              Text(
                status,
                style: TextStyle(
                  color: statusColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          adviceMessage,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 12,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  static num? _readWeatherNumber(dynamic value) {
    if (value is num && value.isFinite) return value;
    return null;
  }

  List<ShowingTooltipIndicators> _temperatureLabels(List<FlSpot> spots) {
    if (spots.isEmpty) return const [];
    final bar = LineChartBarData(
      spots: spots,
      isCurved: true,
      color: TerraTheme.olive,
      barWidth: 3,
      dotData: const FlDotData(show: true),
    );
    return spots
        .map((spot) => ShowingTooltipIndicators([LineBarSpot(bar, 0, spot)]))
        .toList();
  }

  String _formatTemperature(dynamic value) =>
      value is num ? '${value.toStringAsFixed(0)}°' : '--°';
}

class _WeatherBackdropPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final sunPaint = Paint()
      ..color = const Color(0xFFFFD66B).withValues(alpha: 0.18);
    canvas.drawCircle(
      Offset(size.width * 0.82, size.height * 0.22),
      66,
      sunPaint,
    );

    final farHills = Path()
      ..moveTo(0, size.height * 0.78)
      ..quadraticBezierTo(
        size.width * 0.28,
        size.height * 0.5,
        size.width * 0.52,
        size.height * 0.75,
      )
      ..quadraticBezierTo(
        size.width * 0.75,
        size.height * 0.92,
        size.width,
        size.height * 0.61,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      farHills,
      Paint()..color = Colors.white.withValues(alpha: 0.055),
    );

    final nearHills = Path()
      ..moveTo(0, size.height * 0.9)
      ..quadraticBezierTo(
        size.width * 0.34,
        size.height * 0.68,
        size.width * 0.62,
        size.height * 0.88,
      )
      ..quadraticBezierTo(
        size.width * 0.83,
        size.height * 1.03,
        size.width,
        size.height * 0.82,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      nearHills,
      Paint()..color = const Color(0xFFB7D987).withValues(alpha: 0.1),
    );
  }

  @override
  bool shouldRepaint(covariant _WeatherBackdropPainter oldDelegate) => false;
}
