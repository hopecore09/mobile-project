import 'dart:io';

import 'package:file_manager/src/data/file_listing_exception.dart';
import 'package:file_manager/src/data/local_file_system_repository.dart';
import 'package:file_manager/src/domain/file_entry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _repository = LocalFileSystemRepository();

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('file_manager_test_');
  });

  tearDown(() async {
    await root.delete(recursive: true);
  });

  Future<void> writeFile(String name, List<int> bytes) async {
    await File(p.join(root.path, name)).writeAsBytes(bytes);
  }

  Future<void> makeDirectory(String name) async {
    await Directory(p.join(root.path, name)).create();
  }

  group('LocalFileSystemRepository.list', () {
    test('returns an empty list for an empty directory', () async {
      expect(await _repository.list(root.path), isEmpty);
    });

    test('lists directories first, then files, sorted by name', () async {
      await writeFile('b.txt', [1]);
      await writeFile('A.txt', [1]);
      await makeDirectory('zeta');
      await makeDirectory('Alpha');
      final entries = await _repository.list(root.path);
      expect(entries.map((e) => e.name), ['Alpha', 'zeta', 'A.txt', 'b.txt']);
      expect(entries.map((e) => e.kind), [
        FileEntryKind.directory,
        FileEntryKind.directory,
        FileEntryKind.file,
        FileEntryKind.file,
      ]);
    });

    test('reports path, size and modification time of a file', () async {
      await writeFile('data.bin', List<int>.filled(1234, 7));
      final entries = await _repository.list(root.path);
      final stat = await File(p.join(root.path, 'data.bin')).stat();
      expect(entries, hasLength(1));
      expect(entries.single.path, p.join(root.path, 'data.bin'));
      expect(entries.single.size, 1234);
      expect(entries.single.modified, stat.modified);
    });

    test('reports a size of zero for directories', () async {
      await makeDirectory('docs');
      await File(p.join(root.path, 'docs', 'inner.txt')).writeAsBytes([1, 2]);
      final entries = await _repository.list(root.path);
      expect(entries.single.isDirectory, isTrue);
      expect(entries.single.size, 0);
    });

    test('lists only the direct children', () async {
      await makeDirectory('docs');
      await File(p.join(root.path, 'docs', 'inner.txt')).writeAsBytes([1]);
      final entries = await _repository.list(root.path);
      expect(entries.map((e) => e.name), ['docs']);
    });

    test('includes hidden files', () async {
      await writeFile('.hidden', [1]);
      final entries = await _repository.list(root.path);
      expect(entries.map((e) => e.name), ['.hidden']);
    });

    test('lists a symlink to a directory as a directory', () async {
      await makeDirectory('target');
      await Link(p.join(root.path, 'link')).create(p.join(root.path, 'target'));
      final entries = await _repository.list(root.path);
      expect(entries.map((e) => (e.name, e.kind)), [
        ('link', FileEntryKind.directory),
        ('target', FileEntryKind.directory),
      ]);
    });

    test('skips a broken symlink', () async {
      await writeFile('real.txt', [1]);
      await Link(p.join(root.path, 'broken'))
          .create(p.join(root.path, 'missing'));
      final entries = await _repository.list(root.path);
      expect(entries.map((e) => e.name), ['real.txt']);
    });

    test('skips a named pipe', () async {
      await writeFile('real.txt', [1]);
      final result = await Process.run('mkfifo', [p.join(root.path, 'pipe')]);
      expect(result.exitCode, 0);
      final entries = await _repository.list(root.path);
      expect(entries.map((e) => e.name), ['real.txt']);
    }, skip: !Platform.isLinux && !Platform.isAndroid);

    test('does not list device nodes', () async {
      final names = (await _repository.list('/dev')).map((e) => e.name);
      expect(names, isNot(contains('null')));
      expect(names, isNot(contains('zero')));
    }, skip: !Platform.isLinux && !Platform.isAndroid);

    test('throws FileListingException for an unreadable directory', () async {
      await makeDirectory('locked');
      final locked = p.join(root.path, 'locked');
      await Process.run('chmod', ['000', locked]);
      addTearDown(() => Process.run('chmod', ['755', locked]));
      await expectLater(
        _repository.list(locked),
        throwsA(
          isA<FileListingException>().having(
            (e) => e.cause,
            'cause',
            isA<FileSystemException>(),
          ),
        ),
      );
    }, skip: !Platform.isLinux && !Platform.isAndroid);

    test(
      'keeps listing when an entry disappears before it is inspected',
      () async {
        await writeFile('stays.txt', [1]);
        await Link(p.join(root.path, 'gone'))
            .create(p.join(root.path, 'vanished.txt'));
        final entries = await _repository.list(root.path);
        expect(entries.map((e) => e.name), ['stays.txt']);
      },
    );

    test('throws FileListingException for a missing directory', () async {
      final missing = p.join(root.path, 'missing');
      await expectLater(
        _repository.list(missing),
        throwsA(
          isA<FileListingException>()
              .having((e) => e.path, 'path', missing)
              .having((e) => e.cause, 'cause', isA<FileSystemException>()),
        ),
      );
    });

    test('throws FileListingException when the path is a file', () async {
      await writeFile('plain.txt', [1]);
      await expectLater(
        _repository.list(p.join(root.path, 'plain.txt')),
        throwsA(isA<FileListingException>()),
      );
    });
  });
}
