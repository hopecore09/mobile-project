import 'dart:async';

import 'package:file_manager/src/ui/browser/browser_controller.dart';
import 'package:file_manager/src/ui/browser/browser_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_file_system_repository.dart';

FakeFileSystemRepository _repository() => FakeFileSystemRepository({
  '/root': [fakeFile('/root/b.txt'), fakeDirectory('/root/docs')],
  '/root/docs': [fakeFile('/root/docs/inner.txt')],
  '/root/empty': [],
});

void main() {
  group('BrowserController', () {
    test('loads the root with directories first', () async {
      final controller = BrowserController(
        repository: _repository(),
        rootPath: '/root',
      );
      await controller.refresh();
      final state = controller.state as BrowserLoaded;
      expect(state.entries.map((e) => e.name), ['docs', 'b.txt']);
      expect(controller.canGoUp, isFalse);
      controller.dispose();
    });

    test('enters a folder and goes back up to the root only', () async {
      final controller = BrowserController(
        repository: _repository(),
        rootPath: '/root',
      );
      await controller.refresh();
      final docs = (controller.state as BrowserLoaded).entries.first;
      await controller.enter(docs);
      expect(controller.currentPath, '/root/docs');
      expect(controller.canGoUp, isTrue);
      expect(await controller.goUp(), isTrue);
      expect(controller.currentPath, '/root');
      expect(await controller.goUp(), isFalse);
      expect(controller.currentPath, '/root');
      controller.dispose();
    });

    test('ignores taps on files', () async {
      final repository = _repository();
      final controller = BrowserController(
        repository: repository,
        rootPath: '/root',
      );
      await controller.refresh();
      await controller.enter(fakeFile('/root/b.txt'));
      expect(controller.currentPath, '/root');
      expect(repository.listed, ['/root']);
      controller.dispose();
    });

    test('reports a listing failure as a failed state', () async {
      final repository = _repository()..failing.add('/root/docs');
      final controller = BrowserController(
        repository: repository,
        rootPath: '/root',
      );
      await controller.open('/root/docs');
      expect(controller.state, isA<BrowserFailed>());
      expect(
        (controller.state as BrowserFailed).message,
        contains('Permission denied'),
      );
      controller.dispose();
    });

    test('keeps only the result of the latest request', () async {
      final repository = _repository();
      final controller = BrowserController(
        repository: repository,
        rootPath: '/root',
      );
      repository.gate = Completer<void>();
      final slow = controller.open('/root');
      final fast = controller.open('/root/empty');
      repository.gate!.complete();
      await Future.wait([slow, fast]);
      expect(controller.currentPath, '/root/empty');
      expect((controller.state as BrowserLoaded).entries, isEmpty);
      controller.dispose();
    });
  });
}
