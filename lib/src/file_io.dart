import 'dart:typed_data' show ByteData;

/// Whether the current platform is macOS.
bool get isMacOS => false;

/// Whether the current platform is Android.
bool get isAndroid => false;

/// Whether the code is running in a Flutter test.
bool get isTest => false;

/// Stub used on the web, where the app cannot write a logo cache.
Future<void> saveLogoToDeviceFileSystem({
  required String fileHash,
  required List<int> bytes,
}) {
  return Future<void>.value();
}

/// Stub used on the web. There is no on-device logo cache.
Future<ByteData?> loadLogoFromDeviceFileSystem({
  required String fileHash,
}) {
  return Future<ByteData?>.value();
}
