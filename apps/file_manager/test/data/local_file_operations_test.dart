import 'dart:io';

import 'package:file_manager/src/data/file_operation_exception.dart';
import 'package:file_manager/src/data/local_file_operations.dart';
import 'package:file_manager/src/domain/file_names.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _operations = LocalFileOperations();

final _failure = throwsA(isA<FileOperationException>());

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('file_ops_test_');
  });

  tearDown(() async {
    await root.delete(recursive: true);
  });

  String at(String relative) => p.join(root.path, relative);

  Future<void> writeFile(String relative, String content) async {
    final file = File(at(relative));
    await file.parent.create(recursive: true);
    await file.writeAsString(content);
  }

  group('FileNames', () {
    test('accepts ordinary names and rejects unsafe ones', () {
      expect(FileNames.problem('report.txt'), isNull);
      expect(FileNames.problem(' '), isNotNull);
      expect(FileNames.problem('.'), isNotNull);
      expect(FileNames.problem('..'), isNotNull);
      expect(FileNames.problem('a/b'), isNotNull);
      expect(FileNames.problem('x' * 256), isNotNull);
    });
  });

  group('createDirectory', () {
    test('creates a folder', () async {
      await _operations.createDirectory(root.path, 'new');
      expect(await Directory(at('new')).exists(), isTrue);
    });

    test('refuses an existing name and an invalid name', () async {
      await writeFile('taken', 'x');
      await expectLater(
        _operations.createDirectory(root.path, 'taken'),
        _failure,
      );
      await expectLater(
        _operations.createDirectory(root.path, '../out'),
        _failure,
      );
    });
  });

  group('rename', () {
    test('renames a file and a folder', () async {
      await writeFile('a.txt', 'a');
      await Directory(at('dir')).create();
      await _operations.rename(at('a.txt'), 'b.txt');
      await _operations.rename(at('dir'), 'folder');
      expect(await File(at('b.txt')).readAsString(), 'a');
      expect(await Directory(at('folder')).exists(), isTrue);
      expect(await File(at('a.txt')).exists(), isFalse);
    });

    test('refuses to overwrite an existing entry', () async {
      await writeFile('a.txt', 'a');
      await writeFile('b.txt', 'b');
      await expectLater(_operations.rename(at('a.txt'), 'b.txt'), _failure);
      expect(await File(at('b.txt')).readAsString(), 'b');
    });

    test('keeps the entry when the name is unchanged', () async {
      await writeFile('a.txt', 'a');
      await _operations.rename(at('a.txt'), 'a.txt');
      expect(await File(at('a.txt')).readAsString(), 'a');
    });
  });

  group('delete', () {
    test('deletes a file and a non-empty folder', () async {
      await writeFile('a.txt', 'a');
      await writeFile('dir/inner/b.txt', 'b');
      await _operations.delete(at('a.txt'));
      await _operations.delete(at('dir'));
      expect(await root.list().toList(), isEmpty);
    });

    test('deletes a link without touching its target', () async {
      await writeFile('target/keep.txt', 'k');
      await Link(at('link')).create(at('target'));
      await _operations.delete(at('link'));
      expect(await File(at('target/keep.txt')).exists(), isTrue);
    });

    test('reports a missing entry', () async {
      await expectLater(_operations.delete(at('missing')), _failure);
    });
  });

  group('copy', () {
    test('copies a folder tree into another folder', () async {
      await writeFile('src/a.txt', 'a');
      await writeFile('src/sub/b.txt', 'b');
      await Directory(at('dest')).create();
      await _operations.copy(at('src'), at('dest'));
      expect(await File(at('dest/src/a.txt')).readAsString(), 'a');
      expect(await File(at('dest/src/sub/b.txt')).readAsString(), 'b');
      expect(await File(at('src/a.txt')).exists(), isTrue);
    });

    test('copies a directory link as a link instead of following it', () async {
      await writeFile('src/real/a.txt', 'a');
      await Link(at('src/loop')).create(at('src'));
      await Directory(at('dest')).create();
      await _operations.copy(at('src'), at('dest'));
      expect(await FileSystemEntity.isLink(at('dest/src/loop')), isTrue);
      expect(await File(at('dest/src/real/a.txt')).readAsString(), 'a');
    });

    test(
      'refuses copying a folder into itself or onto an existing name',
      () async {
        await writeFile('src/a.txt', 'a');
        await Directory(at('src/inner')).create();
        await expectLater(
          _operations.copy(at('src'), at('src/inner')),
          _failure,
        );
        await expectLater(_operations.copy(at('src'), at('src')), _failure);
        await writeFile('dest/a.txt', 'old');
        await expectLater(
          _operations.copy(at('src/a.txt'), at('dest')),
          _failure,
        );
        expect(await File(at('dest/a.txt')).readAsString(), 'old');
      },
    );

    test('refuses pasting into the same folder', () async {
      await writeFile('a.txt', 'a');
      await expectLater(_operations.copy(at('a.txt'), root.path), _failure);
    });
  });

  test('removes a partial tree when a file copy fails mid-directory', () async {
    await writeFile('src/ok.txt', 'ok');
    await writeFile('src/sub/fail.txt', 'fail');
    await Directory(at('dest')).create();
    final operations = LocalFileOperations(
      copyFile: (source, target) async {
        if (p.basename(source) == 'fail.txt') {
          throw FileSystemException('copy failed', source);
        }
        await File(source).copy(target);
      },
    );
    await expectLater(operations.copy(at('src'), at('dest')), _failure);
    expect(await Directory(at('dest/src')).exists(), isFalse);
    expect(await File(at('src/ok.txt')).readAsString(), 'ok');
    expect(await File(at('src/sub/fail.txt')).readAsString(), 'fail');
  });

  group('move', () {
    test('moves a file and a folder', () async {
      await writeFile('a.txt', 'a');
      await writeFile('src/b.txt', 'b');
      await Directory(at('dest')).create();
      await _operations.move(at('a.txt'), at('dest'));
      await _operations.move(at('src'), at('dest'));
      expect(await File(at('dest/a.txt')).readAsString(), 'a');
      expect(await File(at('dest/src/b.txt')).readAsString(), 'b');
      expect(await File(at('a.txt')).exists(), isFalse);
      expect(await Directory(at('src')).exists(), isFalse);
    });

    test('refuses moving a folder into its own subfolder', () async {
      await writeFile('src/inner/a.txt', 'a');
      await expectLater(_operations.move(at('src'), at('src/inner')), _failure);
      expect(await File(at('src/inner/a.txt')).exists(), isTrue);
    });

    test(
      'cleans a partial destination on a failed cross-volume move',
      () async {
        await writeFile('src/ok.txt', 'ok');
        await writeFile('src/sub/fail.txt', 'fail');
        await Directory(at('dest')).create();
        final operations = LocalFileOperations(
          renameEntity: (source, target) {
            throw FileSystemException(
              'Invalid cross-device link',
              source.path,
              const OSError('Invalid cross-device link', 18),
            );
          },
          copyFile: (source, target) async {
            if (p.basename(source) == 'fail.txt') {
              throw FileSystemException('copy failed', source);
            }
            await File(source).copy(target);
          },
        );
        await expectLater(operations.move(at('src'), at('dest')), _failure);
        expect(await Directory(at('dest/src')).exists(), isFalse);
        expect(await File(at('src/ok.txt')).readAsString(), 'ok');
        expect(await File(at('src/sub/fail.txt')).readAsString(), 'fail');
      },
    );
  });
}
