import 'dart:async';

import 'package:file_manager/src/app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_archive_runner.dart';
import '../support/fake_file_operations.dart';
import '../support/fake_storage_permission.dart';
import '../support/fake_file_system_repository.dart';

FakeFileSystemRepository _repository() => FakeFileSystemRepository({
  '/root': [
    fakeFile('/root/notes.txt', size: 2048),
    fakeDirectory('/root/docs'),
    fakeDirectory('/root/empty'),
  ],
  '/root/docs': [fakeFile('/root/docs/inner.txt')],
  '/root/empty': [],
});

Future<void> _pumpApp(
  WidgetTester tester,
  FakeFileSystemRepository repo,
) async {
  await tester.pumpWidget(
    FileManagerApp(
      repository: repo,
      operations: FakeFileOperations(),
      archiveRunner: FakeArchiveRunner(),
      storagePermission: FakeStoragePermission(),
      rootPath: '/root',
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the root path and entries with folders first', (
    tester,
  ) async {
    await _pumpApp(tester, _repository());
    expect(find.text('/root'), findsOneWidget);
    final names = tester
        .widgetList<ListTile>(find.byType(ListTile))
        .map((tile) => (tile.title! as Text).data)
        .toList();
    expect(names, ['docs', 'empty', 'notes.txt']);
    expect(find.text('2.0 KB'), findsOneWidget);
    expect(find.byTooltip('Up'), findsNothing);
  });

  testWidgets('enters a folder on tap and goes up with the Up button', (
    tester,
  ) async {
    await _pumpApp(tester, _repository());
    await tester.tap(find.text('docs'));
    await tester.pumpAndSettle();
    expect(find.text('/root/docs'), findsOneWidget);
    expect(find.text('inner.txt'), findsOneWidget);
    await tester.tap(find.byTooltip('Up'));
    await tester.pumpAndSettle();
    expect(find.text('/root'), findsOneWidget);
    expect(find.text('docs'), findsOneWidget);
  });

  testWidgets('system back goes up a folder instead of leaving', (
    tester,
  ) async {
    await _pumpApp(tester, _repository());
    await tester.tap(find.text('docs'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('/root'), findsOneWidget);
    expect(find.text('notes.txt'), findsOneWidget);
  });

  testWidgets('shows an empty state', (tester) async {
    await _pumpApp(tester, _repository());
    await tester.tap(find.text('empty'));
    await tester.pumpAndSettle();
    expect(find.text('This folder is empty'), findsOneWidget);
  });

  testWidgets('shows a loading indicator while listing', (tester) async {
    final repository = _repository()..gate = Completer<void>();
    await tester.pumpWidget(
      FileManagerApp(
        repository: repository,
        operations: FakeFileOperations(),
        archiveRunner: FakeArchiveRunner(),
        storagePermission: FakeStoragePermission(),
        rootPath: '/root',
      ),
    );
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    repository.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('docs'), findsOneWidget);
  });

  testWidgets('shows an error with Retry that reloads the folder', (
    tester,
  ) async {
    final repository = _repository()..failing.add('/root');
    await _pumpApp(tester, repository);
    expect(find.textContaining('Permission denied'), findsOneWidget);
    repository.failing.clear();
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('docs'), findsOneWidget);
  });
}
