import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:flutter_application_1/features/auth/data/models/user_profile_model.dart';

abstract interface class AuthRemoteDataSource {
  Future<UserProfileModel> login({
    required String email,
    required String password,
  });

  Future<void> register({
    required String fullName,
    required String email,
    required String password,
  });

  Future<UserProfileModel?> currentUser();

  Future<UserProfileModel> updateProfile(UserProfileModel profile);

  Future<void> logout();

  Future<void> sendPasswordReset(String email);

  Future<void> changePassword(String password);
}

class UnavailableAuthDataSource implements AuthRemoteDataSource {
  const UnavailableAuthDataSource();

  Never _throw() => throw const AuthException(
    'Chưa cấu hình Supabase. Hãy chạy ứng dụng với SUPABASE_URL và SUPABASE_ANON_KEY.',
  );

  @override
  Future<UserProfileModel> login({required String email, required String password}) async => _throw();

  @override
  Future<void> register({required String fullName, required String email, required String password}) async => _throw();

  @override
  Future<UserProfileModel?> currentUser() async => _throw();

  @override
  Future<UserProfileModel> updateProfile(UserProfileModel profile) async => _throw();

  @override
  Future<void> logout() async => _throw();

  @override
  Future<void> sendPasswordReset(String email) async => _throw();

  @override
  Future<void> changePassword(String password) async => _throw();
}

class SupabaseAuthDataSource implements AuthRemoteDataSource {
  SupabaseAuthDataSource(this._client);

  final SupabaseClient _client;

  @override
  Future<UserProfileModel> login({
    required String email,
    required String password,
  }) async {
    await _client.auth.signInWithPassword(email: email, password: password);

    final authUser = _client.auth.currentUser;
    if (authUser?.emailConfirmedAt == null) {
      await _client.auth.signOut();
      throw const AuthException(
        'Email chưa được xác minh. Vui lòng kiểm tra hộp thư VKU trước khi đăng nhập.',
      );
    }

    try {
      final profile = await currentUser();
      if (profile == null) {
        await _client.auth.signOut();
        throw const AuthException('Không tìm thấy hồ sơ người dùng.');
      }
      return profile;
    } catch (_) {
      await _client.auth.signOut();
      rethrow;
    }
  }

  @override
  Future<void> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    await _client.auth.signUp(
      email: email,
      password: password,
      data: {'full_name': fullName},
      // Supabase must return confirmation links to an app URL, not the
      // dashboard's default localhost URL. Add this exact URI to the
      // Supabase Auth redirect allow-list.
      emailRedirectTo: 'vstudy://auth-callback',
    );
  }

  @override
  Future<UserProfileModel?> currentUser() async {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    final row = await _client
        .from('profiles')
        .select()
        .eq('id', user.id)
        .maybeSingle();
    if (row == null) {
      await _client.auth.signOut();
      return null;
    }
    final profile = UserProfileModel.fromJson(row);
    if (profile.isLocked) {
      await _client.auth.signOut();
      throw const AuthException('Tài khoản đã bị khóa.');
    }
    return profile;
  }

  @override
  Future<UserProfileModel> updateProfile(UserProfileModel profile) async {
    final row = await _client
        .from('profiles')
        .update({
          'full_name': profile.fullName,
          'class_name': profile.className,
          'major': profile.major,
          'birthday': profile.birthday?.toIso8601String(),
          'cohort': profile.cohort,
          'avatar_url': profile.avatarUrl,
        })
        .eq('id', profile.id)
        .select()
        .single();
    return UserProfileModel.fromJson(row);
  }

  @override
  Future<void> logout() => _client.auth.signOut();

  @override
  Future<void> sendPasswordReset(String email) => _client.auth.resetPasswordForEmail(email);

  @override
  Future<void> changePassword(String password) async {
    await _client.auth.updateUser(UserAttributes(password: password));
  }
}
