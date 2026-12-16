import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

Future<void> showTimetableWebUnsupportedDialog(BuildContext context) =>
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Chưa hỗ trợ trên web'),
        content: const Text(
          'Chức năng quét thời khóa biểu chỉ dùng được trên ứng dụng Android hoặc iOS.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Đã hiểu'),
          ),
        ],
      ),
    );

Future<ImageSource?> showTimetableSourceDialog(BuildContext context) =>
    showModalBottomSheet<ImageSource>(
      context: context,
      useSafeArea: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Quét thời khóa biểu', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 6),
            const Text('Chụp ảnh hoặc chọn ảnh có sẵn trong thiết bị.'),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => Navigator.pop(context, ImageSource.camera),
              icon: const Icon(Icons.camera_alt_outlined),
              label: const Text('Chụp ảnh'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => Navigator.pop(context, ImageSource.gallery),
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Chọn ảnh từ thư viện'),
            ),
          ],
        ),
      ),
    );

enum TimetableRecoveryAction { retry, manual, close }

Future<TimetableRecoveryAction> showTimetableRecoveryDialog(
  BuildContext context, {
  required String message,
}) async =>
    await showDialog<TimetableRecoveryAction>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Chưa đọc được thời khóa biểu'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(context, TimetableRecoveryAction.close),
            child: const Text('Đóng'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.pop(context, TimetableRecoveryAction.manual),
            child: const Text('Nhập thủ công'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, TimetableRecoveryAction.retry),
            child: const Text('Thử ảnh khác'),
          ),
        ],
      ),
    ) ??
    TimetableRecoveryAction.close;
