import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/features/auth/data/models/user_profile_model.dart';
import 'package:flutter_application_1/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:flutter_application_1/features/auth/data/datasources/auth_remote_datasource.dart';

void main() {
  test(
    'delegates authentication and profile operations to the data source',
    () async {
      final dataSource = _FakeAuthDataSource();
      final repository = AuthRepositoryImpl(dataSource);

      expect(
        (await repository.login(email: 'a', password: 'b')).isRight(),
        isTrue,
      );
      expect(
        (await repository.currentUser()).getRight().toNullable()?.id,
        'u1',
      );
      expect(
        (await repository.register(
          fullName: 'Name',
          email: 'a',
          password: 'b',
        )).isRight(),
        isTrue,
      );
      expect(
        (await repository.updateProfile(_profile.toEntity()))
            .getRight()
            .toNullable()
            ?.fullName,
        'Student',
      );
      expect((await repository.sendPasswordReset('a')).isRight(), isTrue);
      expect((await repository.changePassword('new')).isRight(), isTrue);
      expect((await repository.logout()).isRight(), isTrue);
      expect(dataSource.calls, 7);
    },
  );

  test('converts data source exceptions to authentication failures', () async {
    final repository = AuthRepositoryImpl(
      _FakeAuthDataSource()..failure = Exception('offline'),
    );

    final result = await repository.login(email: 'a', password: 'b');

    expect(result.isLeft(), isTrue);
    expect(result.getLeft().toNullable()?.message, contains('offline'));
  });
}

class _FakeAuthDataSource implements AuthRemoteDataSource {
  Object? failure;
  int calls = 0;

  void _record() {
    calls++;
    if (failure case final error?) throw error;
  }

  @override
  Future<UserProfileModel> login({
    required String email,
    required String password,
  }) async {
    _record();
    return _profile;
  }

  @override
  Future<void> register({
    required String fullName,
    required String email,
    required String password,
  }) async => _record();

  @override
  Future<UserProfileModel?> currentUser() async {
    _record();
    return _profile;
  }

  @override
  Future<UserProfileModel> updateProfile(UserProfileModel profile) async {
    _record();
    return profile;
  }

  @override
  Future<void> logout() async => _record();

  @override
  Future<void> sendPasswordReset(String email) async => _record();

  @override
  Future<void> changePassword(String password) async => _record();
}

const _profile = UserProfileModel(
  id: 'u1',
  fullName: 'Student',
  email: 'student@vku.udn.vn',
  className: '22IT',
  major: 'IT',
  birthday: null,
  cohort: 'K22',
  subjects: [],
  avatarUrl: null,
  role: 'STUDENT',
  isLocked: false,
);
