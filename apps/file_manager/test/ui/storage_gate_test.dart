import 'package:file_manager/src/app.dart';
import 'package:file_manager/src/permissions/storage_permission.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_archive_runner.dart';
import '../support/fake_file_operations.dart';
import '../support/fake_file_system_repository.dart';
import '../support/fake_storage_permission.dart';

const _root = '/storage/emulated/0';

Future<void> _pump(
  WidgetTester tester,
  FakeStoragePermission permission,
) async {
  await tester.pumpWidget(
    FileManagerApp(
      repository: FakeFileSystemRepository({
        _root: [fakeFile('$_root/notes.txt')],
      }),
      operations: FakeFileOperations(),
      archiveRunner: FakeArchiveRunner(),
      storagePermission: permission,
      rootPath: _root,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('opens the browser when access is already granted', (
    tester,
  ) async {
    final permission = FakeStoragePermission();
    await _pump(tester, permission);
    expect(find.text('notes.txt'), findsOneWidget);
    expect(permission.calls, ['check']);
  });

  testWidgets('requests access on start and opens the browser when allowed', (
    tester,
  ) async {
    final permission = FakeStoragePermission(
      status: StorageAccess.denied,
      onRequest: StorageAccess.granted,
    );
    await _pump(tester, permission);
    expect(permission.calls, ['check', 'request']);
    expect(find.text('notes.txt'), findsOneWidget);
  });

  testWidgets('explains a denial and grants access on retry', (tester) async {
    final permission = FakeStoragePermission(status: StorageAccess.denied);
    await _pump(tester, permission);
    expect(find.text('Storage access is needed'), findsOneWidget);
    expect(find.text('notes.txt'), findsNothing);
    permission.onRequest = StorageAccess.granted;
    await tester.tap(find.text('Grant access'));
    await tester.pumpAndSettle();
    expect(find.text('notes.txt'), findsOneWidget);
  });

  testWidgets('sends a permanent denial to the settings', (tester) async {
    final permission = FakeStoragePermission(
      status: StorageAccess.permanentlyDenied,
      afterSettings: StorageAccess.granted,
    );
    await _pump(tester, permission);
    expect(find.text('Grant access'), findsNothing);
    expect(find.textContaining('system settings'), findsOneWidget);
    await tester.tap(find.text('Open settings'));
    await tester.pumpAndSettle();
    expect(permission.calls, ['check', 'request', 'settings', 'check']);
    expect(find.text('notes.txt'), findsOneWidget);
  });

  testWidgets('checks again when the app comes back to the foreground', (
    tester,
  ) async {
    final permission = FakeStoragePermission(status: StorageAccess.denied);
    await _pump(tester, permission);
    permission.status = StorageAccess.granted;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('notes.txt'), findsOneWidget);
  });
}
