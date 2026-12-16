import 'package:flutter_test/flutter_test.dart';
import 'package:terralogic/core/notification_service.dart';

void main() {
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
