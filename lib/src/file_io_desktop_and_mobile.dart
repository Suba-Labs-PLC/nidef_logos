import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// Whether the current platform is macOS.
bool get isMacOS => Platform.isMacOS;

/// Whether the current platform is Android.
bool get isAndroid => Platform.isAndroid;

/// Whether the code is running in a Flutter test.
bool get isTest => Platform.environment.containsKey('FLUTTER_TEST');

/// Writes [bytes] under the application support directory.
///
/// The file name is the catalog SHA-256, so variants that share artwork share
/// one local copy.
Future<void> saveLogoToDeviceFileSystem({
  required String fileHash,
  required List<int> bytes,
}) async {
  final file = await _localFile(fileHash);
  await file.parent.create(recursive: true);
  await file.writeAsBytes(bytes, flush: true);
}

/// Reads a logo previously stored by [saveLogoToDeviceFileSystem].
Future<ByteData?> loadLogoFromDeviceFileSystem({
  required String fileHash,
}) async {
  try {
    final file = await _localFile(fileHash);
    if (!file.existsSync()) {
      return null;
    }
    final contents = await file.readAsBytes();
    if (contents.isEmpty) {
      return null;
    }
    return ByteData.view(Uint8List.fromList(contents).buffer);
  } on Object {
    return null;
  }
}

Future<Directory> get _cacheDirectory async {
  final support = await getApplicationSupportDirectory();
  return Directory('${support.path}${Platform.pathSeparator}nidef_logos');
}

Future<File> _localFile(String fileHash) async {
  final directory = await _cacheDirectory;
  final safeHash = fileHash.toLowerCase().replaceAll(RegExp(r'[^a-f0-9]'), '');
  return File('${directory.path}${Platform.pathSeparator}$safeHash.svg');
}
