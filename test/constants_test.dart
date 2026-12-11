import 'package:flutter_test/flutter_test.dart';
import 'package:paket_care/config/constants.dart';
import 'package:paket_care/models/models.dart';

void main() {
  group('account role parsing', () {
    test('parses each supported role', () {
      expect(UserRoleExt.fromString('parent'), UserRole.parent);
      expect(UserRoleExt.fromString('bhw'), UserRole.bhw);
      expect(UserRoleExt.fromString('nurse'), UserRole.nurse);
      expect(UserRoleExt.fromString('admin'), UserRole.admin);
    });

    test('rejects unknown roles rather than assigning the parent role', () {
      expect(() => UserRoleExt.fromString('supervisor'), throwsFormatException);
    });

    test('rejects account data without an explicit role', () {
      expect(
        () => AppUser.fromJson({
          'id': 'user-1',
          'full_name': 'Test User',
          'created_at': '2026-11-28T00:00:00Z',
        }),
        throwsFormatException,
      );
    });
  });
}
