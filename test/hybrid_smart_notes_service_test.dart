import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:terralogic/features/ai_plant_doctor/data/hybrid_smart_notes_service.dart';

void main() {
  test('deletes only the matching local diagnosis record', () async {
    final target = {
      'user_uid': 'user-1',
      'crop_name_en': 'Olive',
      'disease_name_en': 'Peacock spot',
    };
    final other = {
      'user_uid': 'user-1',
      'crop_name_en': 'Tomato',
      'disease_name_en': 'Early blight',
    };
    SharedPreferences.setMockInitialValues({
      'hybrid_smart_notes_history': [
        jsonEncode(target),
        jsonEncode(other),
        jsonEncode(target),
      ],
    });

    final deleted = await HybridSmartNotesService.deleteLocalRecord(
      record: target,
      userUid: 'user-1',
    );
    final records = await HybridSmartNotesService.loadLocal(userUid: 'user-1');

    expect(deleted, isTrue);
    expect(records, hasLength(2));
    expect(
      records.where((record) => record['disease_name_en'] == 'Peacock spot'),
      hasLength(1),
    );
    expect(
      records.any((record) => record['disease_name_en'] == 'Early blight'),
      isTrue,
    );
  });
}
