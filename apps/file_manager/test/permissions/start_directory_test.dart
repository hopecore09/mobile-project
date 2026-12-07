import 'package:file_manager/src/permissions/start_directory.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('uses the external storage root on Android', () async {
    final path = await StartDirectory.resolve(
      isAndroid: true,
      exists: (path) async => path == StartDirectory.androidExternalRoot,
      documents: () async => '/documents',
    );
    expect(path, StartDirectory.androidExternalRoot);
  });

  test('falls back to the documents folder when the root is missing', () async {
    final path = await StartDirectory.resolve(
      isAndroid: true,
      exists: (_) async => false,
      documents: () async => '/documents',
    );
    expect(path, '/documents');
  });

  test('uses the documents folder on other platforms', () async {
    final path = await StartDirectory.resolve(
      isAndroid: false,
      exists: (_) async => true,
      documents: () async => '/documents',
    );
    expect(path, '/documents');
  });
}
