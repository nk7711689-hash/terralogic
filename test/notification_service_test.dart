import 'package:flutter_test/flutter_test.dart';
import 'package:terralogic/core/notification_service.dart';

void main() {
  test('harvest dates are parsed and bounded by the next 48 hours', () {
    final now = DateTime.utc(2026, 12, 17, 15, 50);

    expect(
      parseHarvestDate('2026-12-19T15:50:00Z'),
      now.add(const Duration(hours: 48)),
    );
    expect(
      harvestDateWithin48Hours(now.add(const Duration(hours: 48)), now),
      isTrue,
    );
    expect(
      harvestDateWithin48Hours(
        now.add(const Duration(hours: 48, minutes: 1)),
        now,
      ),
      isFalse,
    );
    expect(harvestDateWithin48Hours(now, now), isFalse);
    expect(parseHarvestDate('-'), isNull);
    expect(parseHarvestDate('not-a-date'), isNull);
  });

  test('harvest reminders are limited to owners and managers', () {
    expect(
      harvestReminderRecipientUids({
        'owner-1': 'owner',
        'manager-1': 'Manager',
        'worker-1': 'worker',
        'guest-1': 'guest',
        'admin-1': 'admin',
        ' ': 'owner',
      }),
      {'owner-1', 'manager-1'},
    );
  });

  test('task notifications reach all farm roles and exclude the sender', () {
    final recipients = farmTaskRecipientUids(
      members: [
        {'user_uid': 'owner-1', 'role': 'owner'},
        {'uid': 'manager-1', 'role': 'manager'},
        {'user_id': 'worker-1', 'role': 'worker'},
        {'user_uid': 'sender-1', 'role': 'manager'},
        {'uid': '', 'role': 'worker'},
      ],
      profileUids: ['owner-1', 'profile-only-1', 'sender-1', ''],
      senderUid: 'sender-1',
    );

    expect(recipients, {'owner-1', 'manager-1', 'worker-1', 'profile-only-1'});
  });
}
