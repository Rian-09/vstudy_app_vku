import 'dart:js_interop';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

@JS('showSaveFilePicker')
external JSFunction? get _showSaveFilePickerFunction;

@JS('showSaveFilePicker')
external JSPromise<_SaveFileHandle> _showSaveFilePicker(
  _SaveFileOptions options,
);

@JS()
@anonymous
extension type _SaveFileOptions._(JSObject _) implements JSObject {
  external factory _SaveFileOptions({String suggestedName});
}

@JS()
extension type _SaveFileHandle._(JSObject _) implements JSObject {
  external JSPromise<_WritableFile> createWritable();
}

@JS()
extension type _WritableFile._(JSObject _) implements JSObject {
  external JSPromise<JSAny?> write(JSAny data);
  external JSPromise<JSAny?> close();
}

Future<bool> saveDocumentFile({
  required String fileName,
  required String mimeType,
  required Future<Uint8List> Function() loadBytes,
}) async {
  final supportsLocationPicker = _showSaveFilePickerFunction != null;
  if (supportsLocationPicker) {
    late final _SaveFileHandle handle;
    try {
      // Open the native browser dialog before awaiting the network request, so
      // the browser still recognizes this as a direct user action.
      handle = await _showSaveFilePicker(
        _SaveFileOptions(suggestedName: fileName),
      ).toDart;
    } catch (_) {
      // A canceled save dialog should not mark the document downloaded.
      return false;
    }
    final bytes = await loadBytes();
    final writable = await handle.createWritable().toDart;
    await writable.write(bytes.toJS).toDart;
    await writable.close().toDart;
    return true;
  }

  // Browsers without the File System Access API use their normal download
  // flow; the browser's download settings control the destination.
  final bytes = await loadBytes();
  final savedPath = await FilePicker.saveFile(
    fileName: fileName,
    mimeType: mimeType,
    bytes: bytes,
    dialogTitle: 'Tải tài liệu xuống',
  );
  return savedPath != null;
}
