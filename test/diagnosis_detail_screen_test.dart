import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:terralogic/features/ai_plant_doctor/presentation/screens/diagnosis_detail_screen.dart';

void main() {
  testWidgets('shows only essential diagnosis details', (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: DiagnosisDetailScreen(
          isArabic: true,
          record: {
            'crop_name_ar': 'الزيتون',
            'crop_name_en': 'Olive',
            'disease_name_ar': 'عين الطاووس',
            'disease_name_en': 'Peacock spot',
            'display_name': 'الزيتون - عين الطاووس',
            'disease_description': 'مرض فطري يسبب بقعاً دائرية على الأوراق.',
            'confidence': 0.87,
            'farm_code': 'FARM-123',
            'user_uid': 'private-user-id',
            'created_by_uid': 'private-creator-id',
            'disease_raw_key': 'olive_peacock_spot',
            'notes': 'ظهرت بقع على الأوراق',
            'note_category': 'أعراض مرضية',
            'note_analysis': 'انتشار الأعراض حديث',
            'note_guidance': 'حسّن التهوية وتجنب الري فوق الأوراق.',
            'smart_note_recommendation': 'افحص رطوبة التربة',
            'fertilizer': 'سماد متوازن حسب تحليل التربة',
            'treatments': ['إزالة الأوراق المصابة'],
            'created_by_name': 'أحمد',
            'created_at': '2026-03-15T09:07:00',
          },
        ),
      ),
    );

    expect(find.text('لم تُحفظ صورة لهذا التشخيص'), findsOneWidget);
    expect(find.text('النبات'), findsOneWidget);
    expect(find.text('الزيتون'), findsOneWidget);
    expect(find.text('التشخيص'), findsOneWidget);
    expect(find.text('عين الطاووس'), findsOneWidget);
    expect(find.text('ملاحظاتك'), findsOneWidget);
    expect(find.text('ظهرت بقع على الأوراق'), findsOneWidget);
    expect(find.text('تفاصيل المرض'), findsOneWidget);
    expect(find.textContaining('مرض فطري يسبب بقعاً دائرية'), findsOneWidget);
    expect(find.text('الإرشادات الزراعية'), findsOneWidget);
    expect(find.textContaining('حسّن التهوية'), findsOneWidget);
    expect(find.text('التوصية'), findsOneWidget);
    expect(find.textContaining('انتشار الأعراض حديث'), findsOneWidget);
    expect(find.textContaining('افحص رطوبة التربة'), findsOneWidget);
    expect(find.text('السماد الموصى به'), findsOneWidget);
    expect(find.textContaining('سماد متوازن حسب تحليل التربة'), findsOneWidget);
    expect(find.text('العلاجات والإجراءات'), findsOneWidget);
    expect(find.textContaining('إزالة الأوراق المصابة'), findsOneWidget);
    expect(find.text('فئة الملاحظة'), findsOneWidget);
    expect(find.text('شُخّص بواسطة'), findsOneWidget);
    expect(find.text('أحمد'), findsOneWidget);
    expect(find.text('تاريخ التشخيص'), findsOneWidget);
    expect(find.text('15/03/2026 • 09:07'), findsOneWidget);
    expect(find.text('Olive'), findsNothing);
    expect(find.text('87.0%'), findsNothing);
    expect(find.text('FARM-123'), findsNothing);
    expect(find.text('private-user-id'), findsNothing);
    expect(find.text('private-creator-id'), findsNothing);
    expect(find.text('olive_peacock_spot'), findsNothing);
  });
}
