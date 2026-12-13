import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:flutter_application_1/core/theme/auth_theme.dart';
import 'package:flutter_application_1/core/widgets/auth_widgets.dart';
import 'package:flutter_application_1/core/widgets/profile_dialogs.dart';
import 'package:flutter_application_1/features/auth/domain/entities/user_profile.dart';
import 'package:flutter_application_1/features/auth/presentation/providers/auth_providers.dart';
import 'package:flutter_application_1/features/auth/presentation/widgets/profile_widgets.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  static final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  late final UserProfile? _originalUser;
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _classController;
  late final TextEditingController _majorController;
  late final TextEditingController _birthdayController;
  late DateTime _birthday;
  bool _isValidAndChanged = false;
  String? _avatarUrl;
  bool _uploadingAvatar = false;

  @override
  void initState() {
    super.initState();
    _originalUser = ref.read(currentUserProvider);
    final user = _originalUser;
    _avatarUrl = user?.avatarUrl;
    _nameController = TextEditingController(text: user?.fullName ?? '');
    _emailController = TextEditingController(text: user?.email ?? '');
    _classController = TextEditingController(text: user?.className ?? '');
    _majorController = TextEditingController(text: user?.major ?? '');
    _birthday = user?.birthday ?? DateTime.now();
    _birthdayController = TextEditingController(text: _formatDate(_birthday));
    for (final controller in [
      _nameController,
      _classController,
      _majorController,
    ]) {
      controller.addListener(_updateValidity);
    }
    _updateValidity();
  }

  bool get _hasChanges {
    final user = _originalUser;
    return user != null &&
        (_nameController.text.trim() != user.fullName ||
            _classController.text.trim() != user.className ||
            _majorController.text.trim() != user.major ||
            _birthday != user.birthday);
  }

  void _updateValidity() {
    final isValidAndChanged =
        _hasChanges &&
        _nameController.text.trim().isNotEmpty &&
        _emailPattern.hasMatch(_emailController.text.trim()) &&
        _classController.text.trim().isNotEmpty &&
        _majorController.text.trim().isNotEmpty;
    if (isValidAndChanged != _isValidAndChanged && mounted) {
      setState(() => _isValidAndChanged = isValidAndChanged);
    }
  }

  Future<void> _selectBirthday() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _birthday,
      firstDate: DateTime(1940),
      lastDate: DateTime.now(),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(
            primary: AuthColors.navy,
            onPrimary: Colors.white,
            surface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (selected == null || !mounted) return;
    setState(() {
      _birthday = selected;
      _birthdayController.text = _formatDate(selected);
    });
    _updateValidity();
  }

  Future<void> _saveChanges() async {
    final originalUser = _originalUser;
    if (!_isValidAndChanged || originalUser == null) return;
    final updatedUser = originalUser.copyWith(
      fullName: _nameController.text.trim(),
      className: _classController.text.trim(),
      major: _majorController.text.trim(),
      birthday: _birthday,
      avatarUrl: _avatarUrl,
    );
    if (!await ref.read(authControllerProvider.notifier).updateProfile(updatedUser)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không thể cập nhật hồ sơ.')),
      );
      return;
    }

    if (!mounted) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color(0x8FFFFFFF),
      builder: (context) => const SuccessPopup(message: 'Cập nhật thành công!'),
    );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _selectAvatar() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1200,
    );
    if (image == null || !mounted) return;
    final user = _originalUser;
    if (user == null) return;
    setState(() => _uploadingAvatar = true);
    try {
      final extension = image.name.contains('.')
          ? image.name.split('.').last.toLowerCase()
          : 'jpg';
      final path = '${user.id}/${DateTime.now().microsecondsSinceEpoch}.$extension';
      final storage = Supabase.instance.client.storage.from('profile-avatars');
      await storage.uploadBinary(
        path,
        await image.readAsBytes(),
        fileOptions: FileOptions(
          upsert: true,
          contentType: extension == 'png' ? 'image/png' : 'image/jpeg',
        ),
      );
      final url = storage.getPublicUrl(path);
      final updated = user.copyWith(avatarUrl: url);
      if (!await ref.read(authControllerProvider.notifier).updateProfile(updated)) {
        throw Exception('Không lưu được ảnh đại diện vào hồ sơ.');
      }
      if (mounted) setState(() => _avatarUrl = url);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không thể cập nhật ảnh đại diện: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  static String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';

  @override
  void dispose() {
    for (final controller in [
      _nameController,
      _emailController,
      _classController,
      _majorController,
      _birthdayController,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = _originalUser;
    if (user == null) {
      return const Scaffold(
        body: Center(child: Text('Không tìm thấy hồ sơ người dùng.')),
      );
    }
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AuthBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ProfileHeader(
                  user: user.copyWith(avatarUrl: _avatarUrl),
                  showIdentity: false,
                  onBack: () => Navigator.of(context).maybePop(),
                  onEdit: _uploadingAvatar ? () {} : _selectAvatar,
                ),
                const SizedBox(height: 32),
                ProfileInputField(
                  label: 'Họ và tên',
                  controller: _nameController,
                ),
                const SizedBox(height: 28),
                ProfileInputField(
                  label: 'Email VKU',
                  controller: _emailController,
                  readOnly: true,
                ),
                const SizedBox(height: 28),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 84,
                      child: ProfileInputField(
                        label: 'Lớp',
                        controller: _classController,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ProfileInputField(
                        label: 'Ngành',
                        controller: _majorController,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                ProfileInputField(
                  label: 'Ngày sinh',
                  controller: _birthdayController,
                  readOnly: true,
                  onTap: _selectBirthday,
                ),
                const SizedBox(height: 52),
                Center(
                  child: SizedBox(
                    width: 263,
                    child: PrimaryButton(
                      label: 'Lưu thay đổi',
                      onPressed: _isValidAndChanged ? _saveChanges : null,
                      height: 54,
                      borderRadius: 20,
                      showArrow: false,
                      disabledBackgroundColor: const Color(0xFFA5A7AB),
                      disabledForegroundColor: Colors.white,
                      textStyle: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 20,
                        height: 26 / 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
