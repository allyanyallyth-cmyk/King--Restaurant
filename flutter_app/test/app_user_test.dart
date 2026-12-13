import 'package:flutter_test/flutter_test.dart';
import 'package:king_restaurant_app/models/app_user.dart';

void main() {
  group('AppUser role parsing', () {
    test('parses all supported role values', () {
      for (final role in AppRole.values) {
        final user = AppUser.fromMap('uid-1', {
          'name': 'Test',
          'phone': '0500000000',
          'restaurantId': 'restaurant-1',
          'role': role.name,
        });
        expect(user.role, role);
        expect(user.uid, 'uid-1');
      }
    });

    test('rejects unknown roles', () {
      expect(
        () => AppUser.fromMap('uid-1', {
          'name': 'Test',
          'restaurantId': 'restaurant-1',
          'role': 'owner',
        }),
        throwsStateError,
      );
    });
  });
}
