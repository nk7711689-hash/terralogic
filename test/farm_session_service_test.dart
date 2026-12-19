import 'package:flutter_test/flutter_test.dart';
import 'package:terralogic/core/farm_session_service.dart';

void main() {
  test('farm settings require an active farm and an owner or manager role', () {
    expect(canManageFarmSettingsFor('owner', 'FARM-1234'), isTrue);
    expect(canManageFarmSettingsFor('manager', 'FARM-1234'), isTrue);
    expect(canManageFarmSettingsFor('worker', 'FARM-1234'), isFalse);
    expect(canManageFarmSettingsFor('admin', 'FARM-1234'), isFalse);
    expect(canManageFarmSettingsFor('owner', ''), isFalse);
    expect(canManageFarmSettingsFor(null, 'FARM-1234'), isFalse);
  });

  test('farm deletion is limited to the owner', () {
    expect(canDeleteFarmFor('owner', 'FARM-1234'), isTrue);
    expect(canDeleteFarmFor('manager', 'FARM-1234'), isFalse);
    expect(canDeleteFarmFor('owner', ''), isFalse);
  });

  test(
    'per-permission allowlists restrict enabled permissions to selected staff',
    () {
      expect(
        canAccessFarmPermission(
          role: 'worker',
          uid: 'worker-a',
          enabled: true,
          allowedUserIds: const ['worker-a'],
        ),
        isTrue,
      );
      expect(
        canAccessFarmPermission(
          role: 'worker',
          uid: 'worker-b',
          enabled: true,
          allowedUserIds: const ['worker-a'],
        ),
        isFalse,
      );
      expect(
        canAccessFarmPermission(
          role: 'worker',
          uid: 'worker-b',
          enabled: true,
          allowedUserIds: const [],
        ),
        isTrue,
      );
      expect(
        canAccessFarmPermission(
          role: 'worker',
          uid: 'worker-a',
          enabled: false,
          allowedUserIds: const ['worker-a'],
        ),
        isFalse,
      );
      expect(
        canAccessFarmPermission(
          role: 'manager',
          uid: 'manager-1',
          enabled: false,
          allowedUserIds: const [],
        ),
        isTrue,
      );
    },
  );

  test(
    'editable worker and manager codes require distinct expected formats',
    () {
      expect(isValidWorkerAccessCode(' farm-ab12 '), isTrue);
      expect(isValidWorkerAccessCode('ADM-AB12'), isFalse);
      expect(isValidManagerAccessCode('adm-9Zx4'), isTrue);
      expect(isValidManagerAccessCode('FARM-9ZX4'), isFalse);
      expect(normalizeFarmAccessCode(' adm-9zx4 '), 'ADM-9ZX4');
    },
  );

  test('farm team identity keys normalize uid, email, and phone aliases', () {
    expect(
      farmTeamIdentityKeys({
        'uid': 'member-1',
        'email': 'Samer@Example.com ',
        'phone': '079 123-4567',
      }),
      {'uid:member-1', 'email:samer@example.com', 'phone:+962791234567'},
    );
  });

  test('farm team records deduplicate by uid or normalized contact', () {
    final input = <Map<String, dynamic>>[
      {
        'uid': 'member-1',
        'email': 'samer@example.com',
        'phone': '+962791234567',
        'role': 'worker',
      },
      {'uid': 'member-2', 'email': 'manager@example.com', 'role': 'manager'},
      {'user_id': 'member-1', 'email': 'other@example.com', 'role': 'admin'},
      {'uid': 'member-3', 'phone': '079 555 1234', 'role': 'owner'},
      {'uid': 'member-4', 'email': 'admin@example.com', 'role': 'admin'},
    ];
    final records = deduplicateFarmTeamRecords(input, (record) => record);

    expect(records, hasLength(4));
    expect(records.map((record) => record['role']), [
      'worker',
      'manager',
      'owner',
      'admin',
    ]);
  });

  test(
    'joined-member upsert keeps staff edits and supplies missing defaults',
    () {
      final existing = buildFarmMemberWorkerData(
        farmCode: 'FARM-1234',
        uid: 'member-1',
        role: 'worker',
        profile: {
          'name': 'Samer Updated',
          'email': 'Samer@Example.com',
          'phone': '079 123-4567',
          'photo_url': 'https://images.example.com/samer.jpg',
        },
        existing: {
          'role': 'Agronomist',
          'member_role': 'worker',
          'salary': 75.0,
          'status': 'inactive',
          'photo_url': 'https://images.example.com/old-photo.jpg',
        },
      );
      final fresh = buildFarmMemberWorkerData(
        farmCode: 'FARM-5678',
        uid: 'member-2',
        role: 'manager',
        profile: {'name': 'Rana'},
        existing: {},
      );

      expect(existing['role'], 'Agronomist');
      expect(existing['member_role'], 'worker');
      expect(existing['salary'], 75.0);
      expect(existing['status'], 'inactive');
      expect(existing['phone'], '+962791234567');
      expect(existing['email'], 'samer@example.com');
      expect(existing['photo_url'], 'https://images.example.com/samer.jpg');
      expect(fresh['role'], 'manager');
      expect(fresh['status'], 'active');
      expect(fresh['salary'], 0.0);
      expect(fresh['photo_url'], '');
    },
  );
}
