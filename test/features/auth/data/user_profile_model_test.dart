import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/features/auth/data/models/user_profile_model.dart';

void main() {
  test('round trips a profile and accepts optional database fields', () {
    final model = UserProfileModel.fromJson({
      'id': 'student-1',
      'full_name': 'VKU Student',
      'email': 'student@vku.udn.vn',
      'class_name': '22IT',
      'major': 'Information Technology',
      'birthday': '2004-03-12',
      'cohort': 'K22',
      'subjects': ['Philosophy', 42],
      'avatar_url': 'https://example.test/avatar.png',
      'role': 'STUDENT',
      'is_locked': false,
    });

    final entity = model.toEntity();
    final decoded = UserProfileModel.fromJson(model.toJson());

    expect(entity.fullName, 'VKU Student');
    expect(entity.subjects, ['Philosophy', '42']);
    expect(entity.birthday, DateTime(2004, 3, 12));
    expect(decoded.toEntity().id, entity.id);
    expect(decoded.toEntity().fullName, entity.fullName);
    expect(decoded.toEntity().subjects, entity.subjects);
    expect(UserProfileModel.fromEntity(entity).toJson(), model.toJson());

    final minimal = UserProfileModel.fromJson({'id': 'minimal'});
    expect(minimal.email, isEmpty);
    expect(minimal.role, 'STUDENT');
    expect(minimal.isLocked, isFalse);
    expect(minimal.birthday, isNull);
  });
}
