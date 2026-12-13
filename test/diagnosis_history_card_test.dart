import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:terralogic/features/ai_plant_doctor/presentation/screens/diagnosis_history_card.dart';

void main() {
  test('rejects records without diagnosis details', () {
    expect(DiagnosisHistoryCard.isValidDiagnosis({}), isFalse);
    expect(
      DiagnosisHistoryCard.isValidDiagnosis({'notes': 'No diagnosis data'}),
      isFalse,
    );
    expect(
      DiagnosisHistoryCard.isValidDiagnosis({
        'crop_name_ar': 'الزيتون',
        'display_name': 'الزيتون',
      }),
      isFalse,
    );
    expect(
      DiagnosisHistoryCard.isValidDiagnosis({'disease_name_ar': 'عين الطاووس'}),
      isTrue,
    );
  });

  test('removes synced local copies while keeping distinct local diagnoses', () {
    final localSyncedRecord = {
      'record_id': 'shared-record-id',
      'crop_name_en': 'Potato',
      'disease_raw_key': 'potato_late_blight',
      'created_at': '2026-03-16T10:00:00',
    };
    final localOnlyRecord = {
      'record_id': 'local-only-record-id',
      'crop_name_en': 'Tomato',
      'disease_raw_key': 'tomato_early_blight',
      'created_at': '2026-03-16T11:00:00',
    };

    final localOnly = DiagnosisHistoryCard.localRecordsNotInCloud(
      [localSyncedRecord, localOnlyRecord],
      [
        {
          'record_id': 'shared-record-id',
          'crop_name_en': 'Potato',
          'disease_raw_key': 'potato_late_blight',
        },
      ],
    );

    expect(localOnly, [localOnlyRecord]);
  });

  test('matches legacy local and cloud copies without a shared record ID', () {
    final localRecord = {
      'crop_name_en': 'Potato',
      'disease_raw_key': 'potato_late_blight',
      'user_uid': 'user-1',
      'notes': 'dark spots',
      'created_at': '2026-03-16T10:00:00',
    };
    final cloudRecord = {
      'crop_name_en': 'Potato',
      'disease_raw_key': 'potato_late_blight',
      'created_by_uid': 'user-1',
      'notes': 'dark spots',
      'createdAt': Timestamp.fromDate(DateTime(2026, 3, 16, 10, 0, 20)),
    };

    expect(
      DiagnosisHistoryCard.isSameDiagnosisRecord(localRecord, cloudRecord),
      isTrue,
    );
    expect(
      DiagnosisHistoryCard.isSameDiagnosisRecord(localRecord, {
        ...cloudRecord,
        'createdAt': Timestamp.fromDate(DateTime(2026, 3, 16, 10, 1)),
      }),
      isFalse,
    );
  });

  testWidgets('renders local and Firestore records with the same card style', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var localOpened = false;
    var cloudOpened = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              DiagnosisHistoryCard(
                isArabic: true,
                record: const {
                  'crop_name_ar': 'الزيتون',
                  'disease_name_ar': 'عين الطاووس',
                  'notes': 'بقع داكنة على الأوراق',
                  'smart_note_recommendation': 'افحص رطوبة التربة',
                  'created_by_name': 'علي',
                  'created_at': '2026-03-15T09:07:00',
                },
                onTap: () => localOpened = true,
                action: IconButton(
                  onPressed: () {},
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ),
              DiagnosisHistoryCard(
                isArabic: true,
                record: {
                  'crop_name_ar': 'البطاطا',
                  'disease_name_ar': 'اللفحة المبكرة',
                  'notes': 'اصفرار الأوراق السفلية',
                  'note_guidance': 'أزل الأوراق المصابة',
                  'created_by_name': 'مريم',
                  'createdAt': Timestamp.fromDate(DateTime(2026, 3, 16, 10)),
                },
                onTap: () => cloudOpened = true,
                action: IconButton(
                  onPressed: () {},
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final cards = tester.widgetList<Card>(find.byType(Card)).toList();
    expect(cards, hasLength(2));
    expect(cards[0].color, Colors.white);
    expect(cards[1].color, Colors.white);
    expect(cards[0].shape.runtimeType, cards[1].shape.runtimeType);
    expect(find.text('15/03/2026 • 09:07'), findsOneWidget);
    expect(find.text('16/03/2026 • 10:00'), findsOneWidget);
    expect(find.text('بواسطة: علي'), findsOneWidget);
    expect(find.text('بواسطة: مريم'), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline_rounded), findsNWidgets(2));
    expect(find.textContaining('بقع داكنة على الأوراق'), findsNothing);
    expect(find.textContaining('افحص رطوبة التربة'), findsNothing);
    expect(find.textContaining('أزل الأوراق المصابة'), findsNothing);

    await tester.tap(find.text('الزيتون · عين الطاووس'));
    expect(localOpened, isTrue);
    await tester.tap(find.text('البطاطا · اللفحة المبكرة'));
    expect(cloudOpened, isTrue);
  });

  testWidgets('shows plant name when display name contains only diagnosis', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DiagnosisHistoryCard(
            isArabic: false,
            record: const {
              'crop_name_en': 'Olive',
              'disease_name_en': 'Blight',
              'display_name': 'Blight',
            },
            onTap: () {},
          ),
        ),
      ),
    );

    expect(find.text('Olive · Blight'), findsOneWidget);
  });

  testWidgets(
    'wraps long card content and preserves a tappable delete button',
    (tester) async {
      tester.view.physicalSize = const Size(240, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var opened = false;
      var deleted = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 220,
                child: DiagnosisHistoryCard(
                  isArabic: true,
                  record: const {
                    'crop_name_ar': 'البطاطا',
                    'disease_name_ar':
                        'اللفحة المتأخرة الناتجة عن Phytophthora infestans',
                    'created_by_name': 'مزارع تجريبي طويل الاسم',
                    'created_at': '2026-03-16T10:00:00',
                  },
                  onTap: () => opened = true,
                  action: IconButton(
                    onPressed: () => deleted = true,
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      final cardRect = tester.getRect(find.byType(Card));
      final deleteIconRect = tester.getRect(
        find.byIcon(Icons.delete_outline_rounded),
      );
      expect(tester.takeException(), isNull);
      expect(cardRect.contains(deleteIconRect.topLeft), isTrue);
      expect(cardRect.contains(deleteIconRect.bottomRight), isTrue);
      expect(tester.getSize(find.byType(Card)).height, greaterThan(80));

      await tester.tap(find.byIcon(Icons.delete_outline_rounded));
      expect(deleted, isTrue);
      expect(opened, isFalse);
    },
  );
}
