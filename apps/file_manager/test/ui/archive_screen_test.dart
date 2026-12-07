import 'package:custom_archiver/custom_archiver.dart';
import 'package:file_manager/src/app.dart';
import 'package:file_manager/src/ui/dialogs/archive_progress_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_archive_runner.dart';
import '../support/fake_file_operations.dart';
import '../support/fake_storage_permission.dart';
import '../support/fake_file_system_repository.dart';

const _root = '/nonexistent-root-for-tests';

FakeFileSystemRepository _repository() => FakeFileSystemRepository({
  _root: [
    fakeFile('$_root/notes.txt'),
    fakeFile('$_root/photos.hpa'),
    fakeDirectory('$_root/docs'),
  ],
});

Future<FakeArchiveRunner> _pump(WidgetTester tester) async {
  final runner = FakeArchiveRunner();
  await tester.pumpWidget(
    FileManagerApp(
      repository: _repository(),
      operations: FakeFileOperations(),
      archiveRunner: runner,
      storagePermission: FakeStoragePermission(),
      rootPath: _root,
    ),
  );
  await tester.pumpAndSettle();
  return runner;
}

Future<void> _startPack(WidgetTester tester) async {
  await tester.longPress(find.text('notes.txt'));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Pack'));
  await tester.pumpAndSettle();
  expect(find.widgetWithText(TextField, 'notes.hpa'), findsOneWidget);
  await tester.tap(find.widgetWithText(FilledButton, 'Pack'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  testWidgets('packs the selection with a progress dialog', (tester) async {
    final runner = await _pump(tester);
    await _startPack(tester);
    expect(runner.calls, ['pack $_root $_root/notes.txt $_root/notes.hpa']);
    expect(find.text('Packing notes.hpa'), findsOneWidget);
    final task = runner.tasks.single;
    task.emit(50, 100, path: 'notes.txt');
    await tester.pump();
    expect(find.text('50%'), findsOneWidget);
    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, 0.5);
    await task.finish();
    await tester.pumpAndSettle();
    expect(find.text('Packing notes.hpa'), findsNothing);
    expect(find.text('Packed into notes.hpa'), findsOneWidget);
    expect(find.text('1 selected'), findsNothing);
  });

  testWidgets('Cancel asks the task to stop and shows the result', (
    tester,
  ) async {
    final runner = await _pump(tester);
    await _startPack(tester);
    final task = runner.tasks.single;
    await tester.tap(
      find.descendant(
        of: find.byType(ArchiveProgressDialog),
        matching: find.text('Cancel'),
      ),
    );
    await tester.pump();
    expect(task.cancelled, isTrue);
    expect(find.text('Cancelling…'), findsOneWidget);
    await task.finish(
      const ArchiverException(
        ArchiverError.cancelled,
        'Operation was cancelled',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('The operation was cancelled'), findsOneWidget);
    expect(find.text('1 selected'), findsOneWidget);
  });

  testWidgets('tapping an archive unpacks it after confirmation', (
    tester,
  ) async {
    final runner = await _pump(tester);
    await tester.tap(find.text('photos.hpa'));
    await tester.pumpAndSettle();
    expect(find.text('Unpack photos.hpa into this folder?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Unpack'));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Unpacking photos.hpa'), findsOneWidget);
    expect(runner.calls, ['unpack $_root/photos.hpa $_root/photos']);
    await runner.tasks.single.finish(
      const ArchiverException(ArchiverError.crcMismatch, 'raw'),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('The archive is damaged: a checksum does not match'),
      findsOneWidget,
    );
  });

  testWidgets('tapping an ordinary file does nothing', (tester) async {
    final runner = await _pump(tester);
    await tester.tap(find.text('notes.txt'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(runner.calls, isEmpty);
  });
}
