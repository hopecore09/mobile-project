import 'dart:io';

import 'package:custom_archiver/custom_archiver.dart';
import 'package:file_manager/src/archiving/directory_entry_target.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('target_test_');
  });

  tearDown(() async {
    await root.delete(recursive: true);
  });

  test('writes files and directories under the root', () async {
    final target = DirectoryEntryTarget(root.path);
    await target.createDirectory(const EntryHeader.directory(path: 'empty'));
    final sink = await target.create(
      const EntryHeader.file(path: 'a/b.txt', originalSize: 2),
    );
    sink.add([104, 105]);
    await sink.close();
    expect(await File(p.join(root.path, 'a', 'b.txt')).readAsString(), 'hi');
    expect(await Directory(p.join(root.path, 'empty')).exists(), isTrue);
  });

  test('abort closes and deletes the partial file', () async {
    final target = DirectoryEntryTarget(root.path);
    const header = EntryHeader.file(path: 'partial.bin', originalSize: 10);
    final sink = await target.create(header);
    sink.add([1, 2, 3]);
    await target.abort(header);
    await sink.close();
    expect(await File(p.join(root.path, 'partial.bin')).exists(), isFalse);
  });
}
