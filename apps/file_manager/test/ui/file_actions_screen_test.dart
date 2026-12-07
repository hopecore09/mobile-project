import 'package:file_manager/src/app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_archive_runner.dart';
import '../support/fake_file_operations.dart';
import '../support/fake_storage_permission.dart';
import '../support/fake_file_system_repository.dart';

FakeFileSystemRepository _repository() => FakeFileSystemRepository({
  '/root': [
    fakeFile('/root/notes.txt'),
    fakeFile('/root/todo.txt'),
    fakeDirectory('/root/docs'),
  ],
  '/root/docs': [],
});

Future<FakeFileOperations> _pump(WidgetTester tester) async {
  final operations = FakeFileOperations();
  await tester.pumpWidget(
    FileManagerApp(
      repository: _repository(),
      operations: operations,
      archiveRunner: FakeArchiveRunner(),
      storagePermission: FakeStoragePermission(),
      rootPath: '/root',
    ),
  );
  await tester.pumpAndSettle();
  return operations;
}

void main() {
  testWidgets('long press selects and the app bar shows the count', (
    tester,
  ) async {
    await _pump(tester);
    await tester.longPress(find.text('notes.txt'));
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);
    await tester.tap(find.text('todo.txt'));
    await tester.pumpAndSettle();
    expect(find.text('2 selected'), findsOneWidget);
    expect(find.byTooltip('Rename'), findsNothing);
    await tester.tap(find.byTooltip('Clear selection'));
    await tester.pumpAndSettle();
    expect(find.text('/root'), findsOneWidget);
  });

  testWidgets('renames the selected item through the dialog', (tester) async {
    final operations = await _pump(tester);
    await tester.longPress(find.text('notes.txt'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Rename'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'notes.txt'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'renamed.txt');
    await tester.tap(find.widgetWithText(FilledButton, 'Rename'));
    await tester.pumpAndSettle();
    expect(operations.calls, ['rename /root/notes.txt renamed.txt']);
    expect(find.text('/root'), findsOneWidget);
  });

  testWidgets('rename dialog rejects an invalid name', (tester) async {
    final operations = await _pump(tester);
    await tester.longPress(find.text('notes.txt'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Rename'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'a/b');
    await tester.tap(find.widgetWithText(FilledButton, 'Rename'));
    await tester.pumpAndSettle();
    expect(find.text('Name cannot contain "/"'), findsOneWidget);
    expect(operations.calls, isEmpty);
  });

  testWidgets('delete asks for confirmation first', (tester) async {
    final operations = await _pump(tester);
    await tester.longPress(find.text('notes.txt'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Delete 1 item(s)?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(operations.calls, isEmpty);
    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(operations.calls, ['delete /root/notes.txt']);
  });

  testWidgets('copies into another folder with Paste here', (tester) async {
    final operations = await _pump(tester);
    await tester.longPress(find.text('notes.txt'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Copy'));
    await tester.pumpAndSettle();
    expect(find.text('Copy 1 item(s)'), findsOneWidget);
    await tester.tap(find.text('docs'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Paste here'));
    await tester.pumpAndSettle();
    expect(operations.calls, ['copy /root/notes.txt /root/docs']);
    expect(find.text('Paste here'), findsNothing);
  });

  testWidgets('moves an item and shows errors in a snack bar', (tester) async {
    final operations = await _pump(tester);
    operations.failWith = 'todo.txt already exists';
    await tester.longPress(find.text('todo.txt'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Move'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('docs'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Paste here'));
    await tester.pumpAndSettle();
    expect(operations.calls, ['move /root/todo.txt /root/docs']);
    expect(find.text('todo.txt already exists'), findsOneWidget);
  });

  testWidgets('creates a folder in the current directory', (tester) async {
    final operations = await _pump(tester);
    await tester.tap(find.byTooltip('New folder'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'photos');
    await tester.tap(find.widgetWithText(FilledButton, 'Create'));
    await tester.pumpAndSettle();
    expect(operations.calls, ['mkdir /root photos']);
  });
}
