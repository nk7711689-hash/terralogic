import 'package:terralogic/features/weather_climate/data/irrigation_weather_service.dart';

enum AgriculturalAlertCategory {
  heat,
  cold,
  rain,
  wind,
  irrigation,
  manager,
  task,
}

class AgriculturalAlertTemplate {
  const AgriculturalAlertTemplate({
    required this.category,
    required this.titleArabic,
    required this.titleEnglish,
    required this.messageArabic,
    required this.messageEnglish,
    this.managerOnly = false,
  });

  final AgriculturalAlertCategory category;
  final String titleArabic;
  final String titleEnglish;
  final String messageArabic;
  final String messageEnglish;
  final bool managerOnly;
}

class AgriculturalWeatherAlert {
  const AgriculturalWeatherAlert({
    required this.category,
    required this.forecast,
    this.managerOnly = false,
  });

  final AgriculturalAlertCategory category;
  final AgriculturalWeatherForecastDay forecast;
  final bool managerOnly;
}

class AgriculturalWeatherAlertEngine {
  static const templates = <AgriculturalAlertTemplate>[
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.heat,
      titleArabic: 'موجة حر متوقعة',
      titleEnglish: 'Heat expected',
      messageArabic:
          'توقّع حرارة قصوى تبلغ {max}°م في {day}. اسقِ عند الحاجة فجراً وافحص النباتات الصغيرة.',
      messageEnglish:
          'A high of {max}°C is expected {day}. Irrigate before dawn if needed and check young plants.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.heat,
      titleArabic: 'استعد لارتفاع الحرارة',
      titleEnglish: 'Prepare for rising heat',
      messageArabic:
          'تقترب الحرارة من {max}°م في {day}. تجنّب الري وقت الظهيرة وراقب ذبول الأوراق.',
      messageEnglish:
          'Temperatures near {max}°C are expected {day}. Avoid midday irrigation and watch for wilting.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.heat,
      titleArabic: 'تنبيه إجهاد حراري للمحاصيل',
      titleEnglish: 'Crop heat-stress alert',
      messageArabic:
          'حرارة {max}°م متوقعة {day}. وفّر تهوية للبيوت المحمية ولا تُجهد النباتات بالتقليم.',
      messageEnglish:
          '{max}°C is expected {day}. Ventilate greenhouses and avoid stressing plants with pruning.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.heat,
      titleArabic: 'حرارة مرتفعة خلال الأيام المقبلة',
      titleEnglish: 'High temperatures ahead',
      messageArabic:
          'يُتوقع بلوغ {max}°م {day}. افحص رطوبة التربة قبل الري لتقليل الفاقد.',
      messageEnglish:
          'A high of {max}°C is forecast {day}. Check soil moisture before watering to reduce waste.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.heat,
      titleArabic: 'احمِ المحصول من الحر',
      titleEnglish: 'Protect crops from heat',
      messageArabic:
          'توقّع {max}°م {day}. استخدم التظليل للمحاصيل الحساسة وثبّت أغطية البيوت جيداً.',
      messageEnglish:
          '{max}°C is forecast {day}. Shade sensitive crops and secure greenhouse covers.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.heat,
      titleArabic: 'تنبيه حراري للمزرعة',
      titleEnglish: 'Farm heat advisory',
      messageArabic:
          'سترتفع الحرارة إلى {max}°م {day}. راقب الشتلات حديثة الزراعة وقلّل العمل المكشوف وقت الذروة.',
      messageEnglish:
          'Temperatures may reach {max}°C {day}. Check new transplants and limit exposed work at peak heat.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.heat,
      titleArabic: 'طقس حار قادم',
      titleEnglish: 'Hot weather approaching',
      messageArabic:
          'الحرارة المتوقعة {max}°م {day}. فضّل الري بالتنقيط صباحاً وتحقق من سلامة خطوطه.',
      messageEnglish:
          'The forecast high is {max}°C {day}. Prefer morning drip irrigation and check the lines.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.heat,
      titleArabic: 'جهّز الحقول ليوم حار',
      titleEnglish: 'Prepare fields for heat',
      messageArabic:
          'توقّع حرارة {max}°م {day}. أجّل الرش الورقي وقت الحر الشديد واتبع تعليمات المنتج.',
      messageEnglish:
          '{max}°C is expected {day}. Avoid foliar spraying in peak heat and follow product directions.',
    ),

    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.cold,
      titleArabic: 'احتمال صقيع قريب',
      titleEnglish: 'Frost risk ahead',
      messageArabic:
          'قد تهبط الحرارة إلى {min}°م {day}. غطِّ الشتلات الحساسة وافحص إغلاق البيوت المحمية.',
      messageEnglish:
          'Temperatures may fall to {min}°C {day}. Cover sensitive seedlings and check greenhouse closures.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.cold,
      titleArabic: 'تنبيه انخفاض الحرارة',
      titleEnglish: 'Cold-weather alert',
      messageArabic:
          'درجة دنيا متوقعة {min}°م {day}. احمِ الأنابيب المكشوفة وأجّل نقل الشتلات ليلاً.',
      messageEnglish:
          'A low of {min}°C is expected {day}. Protect exposed pipes and avoid moving seedlings at night.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.cold,
      titleArabic: 'برودة مؤثرة على المحاصيل',
      titleEnglish: 'Crop-impacting cold',
      messageArabic:
          'توقّع {min}°م {day}. راقب المحاصيل الحساسة للبرد واستخدم أغطية مناسبة مع تهوية آمنة.',
      messageEnglish:
          '{min}°C is expected {day}. Check cold-sensitive crops and use suitable covers with safe ventilation.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.cold,
      titleArabic: 'استعد لليلة باردة',
      titleEnglish: 'Prepare for a cold night',
      messageArabic:
          'الحرارة الدنيا {min}°م {day}. لا تترك معدات الري أو الخراطيم ممتلئة في العراء.',
      messageEnglish:
          'The low is {min}°C {day}. Do not leave irrigation equipment or hoses full outdoors.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.cold,
      titleArabic: 'حماية المزروعات من البرد',
      titleEnglish: 'Protect crops from cold',
      messageArabic:
          'تقترب الحرارة من {min}°م {day}. افحص الأغطية وثبّتها لتقليل تعرض النباتات للبرد.',
      messageEnglish:
          'Temperatures near {min}°C are expected {day}. Check and secure crop covers.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.cold,
      titleArabic: 'تنبيه برد للمزرعة',
      titleEnglish: 'Farm cold advisory',
      messageArabic:
          'توقّع انخفاضاً إلى {min}°م {day}. احمِ الشتلات والأشجار الحديثة من الهواء البارد.',
      messageEnglish:
          'Temperatures may reach {min}°C {day}. Protect seedlings and recently planted trees from cold air.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.cold,
      titleArabic: 'احتمال تجمد في الحقول',
      titleEnglish: 'Possible freezing conditions',
      messageArabic:
          'قد تسجل المنطقة {min}°م {day}. اتخذ احتياطات الصقيع الملائمة للمحصول وتجنب بلل الأوراق ليلاً.',
      messageEnglish:
          'The area may reach {min}°C {day}. Take crop-appropriate frost precautions and avoid wet foliage overnight.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.cold,
      titleArabic: 'انخفاض حاد متوقع',
      titleEnglish: 'Sharp temperature drop expected',
      messageArabic:
          'درجة الحرارة الدنيا {min}°م {day}. راجع توقعات الفجر واحمِ المحاصيل المكشوفة.',
      messageEnglish:
          'The forecast low is {min}°C {day}. Recheck dawn conditions and protect exposed crops.',
    ),

    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.rain,
      titleArabic: 'أمطار قادمة للمزرعة',
      titleEnglish: 'Rain approaching',
      messageArabic:
          'احتمال المطر {rain}% في {day}. أوقف الري قبل الهطول المتوقع وتأكد من تصريف الحقول.',
      messageEnglish:
          'Rain probability is {rain}% {day}. Pause irrigation before rainfall and check field drainage.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.rain,
      titleArabic: 'منخفض جوي وأمطار محتملة',
      titleEnglish: 'Low-pressure system and rain possible',
      messageArabic:
          'تتزايد مؤشرات الهطول {day} ({rain}%). ثبّت الأغطية وأبعد المعدات عن مجاري المياه.',
      messageEnglish:
          'Rain indicators are increasing {day} ({rain}%). Secure covers and move equipment from runoff paths.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.rain,
      titleArabic: 'تهيأ لهطول المطر',
      titleEnglish: 'Prepare for rainfall',
      messageArabic:
          'قد تهطل أمطار {day} بكمية تقارب {mm} ملم. نظّف قنوات التصريف ولا تفرط في الري.',
      messageEnglish:
          'About {mm} mm of rain may fall {day}. Clear drainage channels and avoid overwatering.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.rain,
      titleArabic: 'تنبيه أمطار للمحاصيل',
      titleEnglish: 'Crop rain advisory',
      messageArabic:
          'احتمال هطول {rain}% {day}. أجّل التسميد أو الرش إلى ما بعد المطر وفق تعليمات المنتج.',
      messageEnglish:
          'Rain probability is {rain}% {day}. Delay fertilizing or spraying until after rain as product directions require.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.rain,
      titleArabic: 'راقب تجمع المياه',
      titleEnglish: 'Watch for standing water',
      messageArabic:
          'توقعات المطر {day} تصل إلى {mm} ملم. افحص المناطق المنخفضة ومخارج الصرف لتجنب الغمر.',
      messageEnglish:
          'Rainfall may reach {mm} mm {day}. Check low spots and outlets to reduce waterlogging.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.rain,
      titleArabic: 'تغير جوي ممطر',
      titleEnglish: 'Wet weather change',
      messageArabic:
          'توقع المطر {rain}% {day}. احمِ المحاصيل المحصودة حديثاً من البلل إن أمكن.',
      messageEnglish:
          'Rain probability is {rain}% {day}. Protect recently harvested produce from getting wet where possible.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.rain,
      titleArabic: 'استعد للمنخفض الجوي',
      titleEnglish: 'Prepare for unsettled weather',
      messageArabic:
          'إشارات الضغط والهطول تنذر بتغير جوي {day}. راجع تثبيت البيوت البلاستيكية ومسارات التصريف.',
      messageEnglish:
          'Pressure and rainfall signals point to unsettled weather {day}. Check greenhouse anchoring and drainage.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.rain,
      titleArabic: 'أمطار قد تؤثر على أعمال الحقل',
      titleEnglish: 'Rain may affect field work',
      messageArabic:
          'الهطول متوقع {day} مع احتمال {rain}%. خطط للأعمال التي تتطلب تربة جافة في وقت آخر.',
      messageEnglish:
          'Rain is expected {day} with {rain}% probability. Reschedule work that requires dry soil.',
    ),

    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.wind,
      titleArabic: 'رياح قوية متوقعة',
      titleEnglish: 'Strong winds expected',
      messageArabic:
          'قد تبلغ سرعة الرياح {wind} كم/س {day}. أوقف الرش وثبّت أغطية البيوت والأدوات الخفيفة.',
      messageEnglish:
          'Winds may reach {wind} km/h {day}. Avoid spraying and secure greenhouse covers and light equipment.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.wind,
      titleArabic: 'أجّل رش المبيدات',
      titleEnglish: 'Delay pesticide spraying',
      messageArabic:
          'الرياح المتوقعة {wind} كم/س {day} قد تسبب انجراف الرذاذ. التزم بحدود سرعة الرياح على ملصق المنتج.',
      messageEnglish:
          'Winds of {wind} km/h may cause spray drift {day}. Follow the product label wind limits.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.wind,
      titleArabic: 'احمِ الأشجار والبيوت المحمية',
      titleEnglish: 'Protect trees and greenhouses',
      messageArabic:
          'توقع رياحاً بسرعة {wind} كم/س {day}. افحص الدعامات وثبّت الأبواب والأغطية بإحكام.',
      messageEnglish:
          'Winds of {wind} km/h are forecast {day}. Check supports and secure doors and covers.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.wind,
      titleArabic: 'تنبيه رياح للمزرعة',
      titleEnglish: 'Farm wind advisory',
      messageArabic:
          'سرعة الرياح قد تصل إلى {wind} كم/س {day}. تجنب الري بالرش وراقب الأشجار حديثة الغرس.',
      messageEnglish:
          'Winds may reach {wind} km/h {day}. Avoid sprinkler irrigation and check newly planted trees.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.wind,
      titleArabic: 'احتمال رقاد المحصول',
      titleEnglish: 'Crop lodging risk',
      messageArabic:
          'رياح قوية بحدود {wind} كم/س متوقعة {day}. افحص دعم النباتات الطويلة والحبوب قبل اشتدادها.',
      messageEnglish:
          'Strong winds near {wind} km/h are expected {day}. Check supports for tall crops and cereals.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.wind,
      titleArabic: 'ثبّت معدات الحقل',
      titleEnglish: 'Secure field equipment',
      messageArabic:
          'توقع رياحاً تبلغ {wind} كم/س {day}. خزّن العبوات الفارغة والأدوات والأغطية غير المثبتة.',
      messageEnglish:
          'Winds may reach {wind} km/h {day}. Store empty containers, tools, and loose covers.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.wind,
      titleArabic: 'لا ترش أثناء هبوب الرياح',
      titleEnglish: 'Do not spray in windy conditions',
      messageArabic:
          'سرعة الرياح المتوقعة {wind} كم/س {day}. انتظر هدوءها لتقليل الانجراف وحماية الحقول المجاورة.',
      messageEnglish:
          'Winds of {wind} km/h are expected {day}. Wait for calmer conditions to limit drift and protect nearby fields.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.wind,
      titleArabic: 'رياح قد تعيق الأعمال الزراعية',
      titleEnglish: 'Wind may disrupt field work',
      messageArabic:
          'الرياح قد تصل إلى {wind} كم/س {day}. أعد جدولة الرش أو العمل على السلالم والمعدات المرتفعة.',
      messageEnglish:
          'Winds may reach {wind} km/h {day}. Reschedule spraying and work on ladders or elevated equipment.',
    ),

    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.irrigation,
      titleArabic: 'توقيت ري أنسب',
      titleEnglish: 'A better irrigation window',
      messageArabic:
          'الجو حار وجاف نسبياً {day}. افحص رطوبة التربة واسقِ فجراً فقط عند حاجة النبات.',
      messageEnglish:
          'Conditions are hot and relatively dry {day}. Check soil moisture and irrigate at dawn only if needed.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.irrigation,
      titleArabic: 'راجع جدول الري',
      titleEnglish: 'Review the irrigation schedule',
      messageArabic:
          'الحرارة المتوقعة {max}°م {day} ترفع التبخر. قدّم الري للصباح الباكر وتجنب الظهيرة.',
      messageEnglish:
          'A high of {max}°C {day} increases evaporation. Prefer early morning and avoid midday.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.irrigation,
      titleArabic: 'تجنب الري قبل المطر',
      titleEnglish: 'Avoid watering before rain',
      messageArabic:
          'احتمال المطر {rain}% {day}. راجع رطوبة التربة وأجّل الري إذا كان الهطول كافياً.',
      messageEnglish:
          'Rain probability is {rain}% {day}. Check soil moisture and delay irrigation if rainfall is sufficient.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.irrigation,
      titleArabic: 'افحص نظام التنقيط',
      titleEnglish: 'Check the drip system',
      messageArabic:
          'طقس دافئ متوقع {day}. افحص النقاطات والتسربات قبل زيادة مدة الري.',
      messageEnglish:
          'Warm weather is expected {day}. Check emitters and leaks before extending irrigation.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.irrigation,
      titleArabic: 'الري الصباحي أفضل',
      titleEnglish: 'Morning irrigation is preferable',
      messageArabic:
          'تجنب ري المحاصيل وقت ذروة الحرارة {day}. اسقِ صباحاً عند الحاجة مع مراعاة نوع التربة.',
      messageEnglish:
          'Avoid peak-heat irrigation {day}. Water in the morning if needed, considering soil type.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.irrigation,
      titleArabic: 'قلّل فاقد مياه الري',
      titleEnglish: 'Reduce irrigation water loss',
      messageArabic:
          'الرياح والحرارة قد تزيدان الفاقد {day}. اختر التنقيط أو انتظر ظروفاً أهدأ للرش.',
      messageEnglish:
          'Wind and heat may increase water loss {day}. Prefer drip irrigation or wait for calmer conditions.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.irrigation,
      titleArabic: 'تحقق من رطوبة منطقة الجذور',
      titleEnglish: 'Check root-zone moisture',
      messageArabic:
          'لا تعتمد على الحرارة وحدها لتحديد الري {day}. افحص منطقة الجذور واسقِ وفق حاجة المحصول.',
      messageEnglish:
          'Do not use temperature alone to decide irrigation {day}. Check root-zone moisture and crop needs.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.irrigation,
      titleArabic: 'خطط للري مع تغير الطقس',
      titleEnglish: 'Adjust irrigation to the forecast',
      messageArabic:
          'راجع توقعات الحرارة والمطر {day} قبل تشغيل الشبكة لتفادي الري الزائد.',
      messageEnglish:
          'Review temperature and rain forecasts {day} before running irrigation to avoid overwatering.',
    ),

    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.manager,
      titleArabic: 'تذكير للمدير: جهّز خطة الحر',
      titleEnglish: 'Manager reminder: heat plan',
      messageArabic:
          'الحرارة المتوقعة {max}°م {day}. راجع توزيع مهام الري والتظليل مع الفريق.',
      messageEnglish:
          'A high of {max}°C is expected {day}. Review irrigation and shading assignments with the team.',
      managerOnly: true,
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.manager,
      titleArabic: 'تذكير للمدير: إجراءات الصقيع',
      titleEnglish: 'Manager reminder: frost actions',
      messageArabic:
          'الحرارة الدنيا {min}°م {day}. حدّد المسؤول عن الأغطية وفحص البيوت المحمية.',
      messageEnglish:
          'The low is {min}°C {day}. Assign cover checks and greenhouse inspections.',
      managerOnly: true,
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.manager,
      titleArabic: 'تذكير للمدير: جهّز التصريف',
      titleEnglish: 'Manager reminder: drainage',
      messageArabic:
          'الأمطار محتملة {day}. راجع جاهزية قنوات الصرف ووزّع فحص المناطق المنخفضة.',
      messageEnglish:
          'Rain is possible {day}. Check drainage readiness and assign low-lying area inspections.',
      managerOnly: true,
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.manager,
      titleArabic: 'تذكير للمدير: أوقف الرش عند الرياح',
      titleEnglish: 'Manager reminder: pause spraying',
      messageArabic:
          'الرياح قد تبلغ {wind} كم/س {day}. نبّه الفريق وأعد جدولة الرش بأمان.',
      messageEnglish:
          'Winds may reach {wind} km/h {day}. Notify the team and reschedule spraying safely.',
      managerOnly: true,
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.manager,
      titleArabic: 'راجع جاهزية الفريق للطقس',
      titleEnglish: 'Review team weather readiness',
      messageArabic:
          'تغير جوي متوقع {day}. تأكد من وضوح المهام وتوفر معدات الحماية المناسبة.',
      messageEnglish:
          'Weather is changing {day}. Confirm task assignments and suitable protective equipment.',
      managerOnly: true,
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.manager,
      titleArabic: 'حدّث أولويات العمل الحقلي',
      titleEnglish: 'Update field-work priorities',
      messageArabic:
          'خطط الأعمال المكشوفة بحسب توقعات {day}، وأجّل المهام غير الآمنة عند الحاجة.',
      messageEnglish:
          'Plan exposed field work around the {day} forecast and postpone unsafe tasks as needed.',
      managerOnly: true,
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.manager,
      titleArabic: 'تذكير للمدير: افحص معدات الطوارئ',
      titleEnglish: 'Manager reminder: inspect supplies',
      messageArabic:
          'راجع الأغطية والدعامات ومستلزمات الصرف قبل طقس {day}، وسجّل النواقص للفريق.',
      messageEnglish:
          'Check covers, supports, and drainage supplies before the {day} weather; note shortages for the team.',
      managerOnly: true,
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.manager,
      titleArabic: 'تذكير للمدير: تابع تنفيذ المهام',
      titleEnglish: 'Manager reminder: follow up on tasks',
      messageArabic:
          'خصص وقتاً لمتابعة مهام الاستعداد للطقس {day} وتحديث الفريق بأي تغير في التوقعات.',
      messageEnglish:
          'Follow up on weather-preparation tasks for {day} and update the team if the forecast changes.',
      managerOnly: true,
    ),

    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.task,
      titleArabic: 'مهمة زراعية مقترحة',
      titleEnglish: 'Suggested farm task',
      messageArabic:
          'قبل طقس {day}، افحص الحقول والمعدات وحدد ما يحتاج إلى تثبيت أو حماية.',
      messageEnglish:
          'Before the {day} weather, inspect fields and equipment and identify what needs securing or protection.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.task,
      titleArabic: 'أضف فحصاً ميدانياً للجدول',
      titleEnglish: 'Add a field check to the schedule',
      messageArabic:
          'خصّص مهمة لفحص رطوبة التربة وتصريف المياه {day} قبل اتخاذ قرار الري.',
      messageEnglish:
          'Schedule a soil-moisture and drainage check {day} before deciding on irrigation.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.task,
      titleArabic: 'ذكّر الفريق بتثبيت الأغطية',
      titleEnglish: 'Remind the team to secure covers',
      messageArabic:
          'أضف فحص الأغطية والأبواب إلى مهام الفريق قبل الرياح أو المطر {day}.',
      messageEnglish:
          'Add cover and door checks to the team tasks before wind or rain {day}.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.task,
      titleArabic: 'نظّم مهمة حماية الشتلات',
      titleEnglish: 'Plan seedling protection',
      messageArabic:
          'راجع الشتلات الحساسة ووزّع مهمة تغطيتها إذا انخفضت الحرارة {day}.',
      messageEnglish:
          'Check sensitive seedlings and assign covering if temperatures fall {day}.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.task,
      titleArabic: 'رتّب أعمال الحقل حسب الطقس',
      titleEnglish: 'Arrange field work around weather',
      messageArabic:
          'قدّم المهام المناسبة وأجّل الرش أو الحراثة إذا لم تلائم ظروف {day}.',
      messageEnglish:
          'Prioritize suitable work and postpone spraying or tillage if {day} conditions are unsuitable.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.task,
      titleArabic: 'أضف فحص قنوات التصريف',
      titleEnglish: 'Add a drainage inspection',
      messageArabic:
          'ضع تنظيف المصارف ومتابعة تجمع المياه ضمن مهام ما قبل المطر {day}.',
      messageEnglish:
          'Add drain clearing and standing-water checks to the pre-rain tasks for {day}.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.task,
      titleArabic: 'تذكير بمراجعة معدات الري',
      titleEnglish: 'Review irrigation equipment',
      messageArabic:
          'افحص الفلاتر والخراطيم قبل الري الصباحي {day} وسجّل أي تسرب يحتاج إلى إصلاح.',
      messageEnglish:
          'Check filters and hoses before morning irrigation {day} and record any leaks to repair.',
    ),
    AgriculturalAlertTemplate(
      category: AgriculturalAlertCategory.task,
      titleArabic: 'تابع سلامة المحصول',
      titleEnglish: 'Follow up on crop condition',
      messageArabic:
          'أضف جولة لمراقبة الذبول أو أضرار الرياح أو البرد بعد تغير الطقس {day}.',
      messageEnglish:
          'Schedule a check for wilting, wind, or cold damage after the weather change {day}.',
    ),
  ];

  static List<AgriculturalWeatherAlert> evaluate(
    List<AgriculturalWeatherForecastDay> forecasts, {
    DateTime? now,
  }) {
    final today = now ?? DateTime.now();
    final startOfToday = DateTime(today.year, today.month, today.day);
    final sorted = [...forecasts]..sort((a, b) => a.date.compareTo(b.date));
    final alerts = <AgriculturalWeatherAlert>[];
    for (var index = 0; index < sorted.length; index++) {
      final forecast = sorted[index];
      final date = DateTime(
        forecast.date.year,
        forecast.date.month,
        forecast.date.day,
      );
      final daysAhead = date.difference(startOfToday).inDays;
      if (daysAhead < 0 || daysAhead > 3) continue;

      final pressureDrop =
          index > 0 &&
          sorted[index - 1].pressureHpa != null &&
          forecast.pressureHpa != null &&
          sorted[index - 1].pressureHpa! - forecast.pressureHpa! >= 8;
      final lowPressure =
          (forecast.pressureHpa != null && forecast.pressureHpa! < 1005) ||
          (pressureDrop && forecast.precipitationProbabilityPercent >= 40);
      final rainExpected =
          forecast.precipitationProbabilityPercent >= 60 ||
          forecast.precipitationMm >= 8 ||
          lowPressure;
      final conditions = <AgriculturalAlertCategory>[];
      if (forecast.maximumTemperatureCelsius >= 35) {
        conditions.add(AgriculturalAlertCategory.heat);
      }
      if (forecast.minimumTemperatureCelsius <= 5) {
        conditions.add(AgriculturalAlertCategory.cold);
      }
      if (rainExpected) conditions.add(AgriculturalAlertCategory.rain);
      if (forecast.maximumWindSpeedKmh >= 35) {
        conditions.add(AgriculturalAlertCategory.wind);
      }
      if (!rainExpected && forecast.maximumTemperatureCelsius >= 32) {
        conditions.add(AgriculturalAlertCategory.irrigation);
      }

      for (final category in conditions) {
        alerts.add(
          AgriculturalWeatherAlert(category: category, forecast: forecast),
        );
      }
      final severeWeather =
          forecast.maximumTemperatureCelsius >= 40 ||
          forecast.minimumTemperatureCelsius <= 0 ||
          forecast.maximumWindSpeedKmh >= 50 ||
          forecast.precipitationMm >= 30;
      if (severeWeather) {
        alerts.add(
          AgriculturalWeatherAlert(
            category: AgriculturalAlertCategory.manager,
            forecast: forecast,
            managerOnly: true,
          ),
        );
        alerts.add(
          AgriculturalWeatherAlert(
            category: AgriculturalAlertCategory.task,
            forecast: forecast,
          ),
        );
      }
    }
    return alerts;
  }

  static AgriculturalAlertTemplate templateFor(
    AgriculturalAlertCategory category,
    DateTime date,
  ) {
    final matching = templates
        .where((template) => template.category == category)
        .toList();
    final index = (date.year + date.month + date.day) % matching.length;
    return matching[index];
  }

  static String render(
    String template,
    AgriculturalWeatherForecastDay forecast, {
    required DateTime today,
    required bool isArabic,
  }) {
    final date = DateTime(
      forecast.date.year,
      forecast.date.month,
      forecast.date.day,
    );
    final daysAhead = date
        .difference(DateTime(today.year, today.month, today.day))
        .inDays;
    final dayLabel = isArabic
        ? daysAhead == 0
              ? 'اليوم'
              : daysAhead == 1
              ? 'غداً'
              : 'بعد $daysAhead أيام'
        : daysAhead == 0
        ? 'today'
        : daysAhead == 1
        ? 'tomorrow'
        : 'in $daysAhead days';
    return template
        .replaceAll('{day}', dayLabel)
        .replaceAll(
          '{max}',
          forecast.maximumTemperatureCelsius.round().toString(),
        )
        .replaceAll(
          '{min}',
          forecast.minimumTemperatureCelsius.round().toString(),
        )
        .replaceAll(
          '{rain}',
          forecast.precipitationProbabilityPercent.round().toString(),
        )
        .replaceAll('{mm}', forecast.precipitationMm.toStringAsFixed(0))
        .replaceAll('{wind}', forecast.maximumWindSpeedKmh.round().toString());
  }
}
