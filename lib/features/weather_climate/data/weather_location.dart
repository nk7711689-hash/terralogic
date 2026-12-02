class WeatherLocation {
  const WeatherLocation({
    required this.nameAr,
    required this.nameEn,
    required this.latitude,
    required this.longitude,
  });

  final String nameAr;
  final String nameEn;
  final double latitude;
  final double longitude;
}

const Map<String, WeatherLocation> jordanWeatherLocations = {
  'Amman': WeatherLocation(
    nameAr: 'عمان',
    nameEn: 'Amman',
    latitude: 31.95,
    longitude: 35.91,
  ),
  'Irbid': WeatherLocation(
    nameAr: 'إربد',
    nameEn: 'Irbid',
    latitude: 32.55,
    longitude: 35.85,
  ),
  'Ajloun': WeatherLocation(
    nameAr: 'عجلون',
    nameEn: 'Ajloun',
    latitude: 32.33,
    longitude: 35.75,
  ),
  'Mafraq': WeatherLocation(
    nameAr: 'المفرق',
    nameEn: 'Mafraq',
    latitude: 32.34,
    longitude: 36.21,
  ),
  'Zarqa': WeatherLocation(
    nameAr: 'الزرقاء',
    nameEn: 'Zarqa',
    latitude: 32.07,
    longitude: 36.08,
  ),
  'Balqa': WeatherLocation(
    nameAr: 'البلقاء',
    nameEn: 'Balqa',
    latitude: 32.03,
    longitude: 35.73,
  ),
  'Madaba': WeatherLocation(
    nameAr: 'مأدبا',
    nameEn: 'Madaba',
    latitude: 31.72,
    longitude: 35.79,
  ),
  'Karak': WeatherLocation(
    nameAr: 'الكرك',
    nameEn: 'Karak',
    latitude: 31.18,
    longitude: 35.70,
  ),
  'Tafilah': WeatherLocation(
    nameAr: 'الطفيلة',
    nameEn: 'Tafilah',
    latitude: 30.84,
    longitude: 35.61,
  ),
  'Maan': WeatherLocation(
    nameAr: 'معان',
    nameEn: 'Maan',
    latitude: 30.19,
    longitude: 36.22,
  ),
  'Aqaba': WeatherLocation(
    nameAr: 'العقبة',
    nameEn: 'Aqaba',
    latitude: 29.53,
    longitude: 35.01,
  ),
  'Jerash': WeatherLocation(
    nameAr: 'جرش',
    nameEn: 'Jerash',
    latitude: 32.27,
    longitude: 35.89,
  ),
};
