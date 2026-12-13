import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_application_1/features/ai_planner/data/datasources/mlkit_ocr_datasource.dart';
import 'package:flutter_application_1/features/ai_planner/domain/entities/ocr_schedule_draft.dart';
import 'package:flutter_application_1/features/schedule/presentation/providers/schedule_providers.dart';
import 'package:flutter_application_1/features/schedule/presentation/widgets/timetable_import_dialogs.dart';

class _FakeEngine implements TimetableTextRecognitionEngine {
  _FakeEngine(this.result);
  final Future<List<RecognizedTimetableBlock>> Function() result;
  @override
  Future<List<RecognizedTimetableBlock>> recognize(String imagePath) =>
      result();
  @override
  Future<void> close() async {}
}

void main() {
  testWidgets('learner can choose camera or photo library', (tester) async {
    ImageSource? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async =>
                  selected = await showTimetableSourceDialog(context),
              child: const Text('Mở'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Mở'));
    await tester.pumpAndSettle();
    expect(find.text('Chụp ảnh'), findsOneWidget);
    expect(find.text('Tải ảnh lên'), findsOneWidget);
    await tester.tap(find.text('Chụp ảnh'));
    await tester.pumpAndSettle();
    expect(selected, ImageSource.camera);

    await tester.tap(find.text('Mở'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tải ảnh lên'));
    await tester.pumpAndSettle();
    expect(selected, ImageSource.gallery);
  });

  testWidgets('web explains unsupported OCR and offers retry/manual recovery', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Column(
              children: [
                TextButton(
                  onPressed: () => showTimetableWebUnsupportedDialog(context),
                  child: const Text('Web'),
                ),
                TextButton(
                  onPressed: () => showTimetableRecoveryDialog(
                    context,
                    message: 'Ảnh không đọc được.',
                  ),
                  child: const Text('Lỗi'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Web'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Android hoặc iOS'), findsOneWidget);
    await tester.tap(find.text('Đã hiểu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lỗi'));
    await tester.pumpAndSettle();
    expect(find.text('Thử ảnh khác'), findsOneWidget);
    expect(find.text('Nhập thủ công'), findsOneWidget);
  });

  test(
    'rejects unsupported file formats and retains recognition progress',
    () async {
      final unsupported = TimetableImportController(
        pickImage: (_) async => XFile('schedule.pdf', name: 'schedule.pdf'),
        ocr: MlKitOcrDataSource(
          engine: _FakeEngine(() async => const []),
          isWeb: () => false,
        ),
      );
      final failed = await unsupported.start(ImageSource.gallery);
      expect(failed?.status, TimetableImportStatus.failed);
      expect(failed?.diagnostics.single, contains('JPG, JPEG hoặc PNG'));

      final recognition = Completer<List<RecognizedTimetableBlock>>();
      final controller = TimetableImportController(
        pickImage: (_) async => XFile('schedule.jpg', name: 'schedule.jpg'),
        ocr: MlKitOcrDataSource(
          engine: _FakeEngine(() => recognition.future),
          isWeb: () => false,
        ),
      );
      final future = controller.start(ImageSource.camera);
      await Future<void>.delayed(Duration.zero);
      expect(controller.state.value?.status, TimetableImportStatus.recognizing);
      recognition.complete(const [
        RecognizedTimetableBlock(
          text: 'HAI',
          left: 100,
          top: 10,
          right: 150,
          bottom: 30,
          readingOrder: 0,
        ),
        RecognizedTimetableBlock(
          text: 'TIET 1',
          left: 0,
          top: 100,
          right: 60,
          bottom: 120,
          readingOrder: 1,
        ),
        RecognizedTimetableBlock(
          text: 'Giai tich',
          left: 100,
          top: 95,
          right: 190,
          bottom: 130,
          readingOrder: 2,
        ),
      ]);
      final result = await future;
      expect(result?.status, TimetableImportStatus.reviewing);
      expect(result?.draft?.entries.single.subject, 'Giai tich');
    },
  );

  test(
    'empty OCR result is recoverable instead of a successful import',
    () async {
      final controller = TimetableImportController(
        pickImage: (_) async => XFile('blank.png', name: 'blank.png'),
        ocr: MlKitOcrDataSource(
          engine: _FakeEngine(() async => const []),
          isWeb: () => false,
        ),
      );

      final result = await controller.start(ImageSource.gallery);

      expect(result?.status, TimetableImportStatus.failed);
      expect(result?.draft?.entries, isEmpty);
    },
  );
}
