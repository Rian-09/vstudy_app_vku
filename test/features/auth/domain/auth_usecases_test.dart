import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:flutter_application_1/core/error/failure.dart';
import 'package:flutter_application_1/features/auth/domain/entities/user_profile.dart';
import 'package:flutter_application_1/features/auth/domain/repositories/auth_repository.dart';
import 'package:flutter_application_1/features/auth/domain/usecases/password_usecases.dart';
import 'package:flutter_application_1/features/auth/domain/usecases/update_profile_usecase.dart';

class _AuthRepository implements AuthRepository {
  String? resetEmail;
  String? changedPassword;
  UserProfile? updatedProfile;

  @override
  Future<Result<UserProfile?>> currentUser() async => right(null);

  @override
  Future<Result<UserProfile>> login({
    required String email,
    required String password,
  }) async => right(_profile);

  @override
  Future<Result<void>> changePassword(String password) async {
    changedPassword = password;
    return right(null);
  }

  @override
  Future<Result<void>> logout() async => right(null);

  @override
  Future<Result<void>> register({
    required String fullName,
    required String email,
    required String password,
  }) async => right(null);

  @override
  Future<Result<void>> sendPasswordReset(String email) async {
    resetEmail = email;
    return right(null);
  }

  @override
  Future<Result<UserProfile>> updateProfile(UserProfile profile) async {
    updatedProfile = profile;
    return right(profile);
  }
}

void main() {
  late _AuthRepository repository;

  setUp(() => repository = _AuthRepository());

  test(
    'normalizes valid password reset email and rejects other domains',
    () async {
      final useCase = SendPasswordResetUseCase(repository);

      final invalid = await useCase('student@example.com');
      expect(invalid.isLeft(), isTrue);
      expect(repository.resetEmail, isNull);

      final valid = await useCase(' Student@VKU.UDN.VN ');
      expect(valid.isRight(), isTrue);
      expect(repository.resetEmail, 'student@vku.udn.vn');
    },
  );

  test('rejects short passwords and forwards valid password changes', () async {
    final useCase = ChangePasswordUseCase(repository);

    final invalid = await useCase('short');
    expect(invalid.isLeft(), isTrue);
    expect(repository.changedPassword, isNull);

    final valid = await useCase('long-enough-password');
    expect(valid.isRight(), isTrue);
    expect(repository.changedPassword, 'long-enough-password');
  });

  test('rejects blank names and forwards valid profile updates', () async {
    final useCase = UpdateProfileUseCase(repository);

    final invalid = await useCase(_profile.copyWith(fullName: '  '));
    expect(invalid.isLeft(), isTrue);
    expect(repository.updatedProfile, isNull);

    final valid = await useCase(_profile);
    expect(valid.isRight(), isTrue);
    expect(repository.updatedProfile, _profile);
  });
}

const _profile = UserProfile(
  id: 'student-1',
  fullName: 'VKU Student',
  email: 'student@vku.udn.vn',
  className: '22IT',
  major: 'Information Technology',
  birthday: null,
  cohort: 'K22',
  subjects: [],
  avatarUrl: null,
  role: 'STUDENT',
  isLocked: false,
);
