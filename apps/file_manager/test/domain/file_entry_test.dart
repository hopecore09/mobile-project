import 'package:file_manager/src/domain/file_entry.dart';
import 'package:file_manager/src/domain/file_entry_order.dart';
import 'package:flutter_test/flutter_test.dart';

final _time = DateTime.utc(2026, 12, 7);

FileEntry _entry(String name, {bool directory = false, int size = 0}) {
  return FileEntry(
    name: name,
    path: '/root/$name',
    kind: directory ? FileEntryKind.directory : FileEntryKind.file,
    size: size,
    modified: _time,
  );
}

void main() {
  group('FileEntry', () {
    test('reports whether it is a directory', () {
      expect(_entry('a', directory: true).isDirectory, isTrue);
      expect(_entry('a').isDirectory, isFalse);
    });

    test('is equal when all fields match', () {
      expect(_entry('a', size: 1), _entry('a', size: 1));
      expect(_entry('a', size: 1).hashCode, _entry('a', size: 1).hashCode);
      expect(_entry('a', size: 1), isNot(_entry('a', size: 2)));
      expect(_entry('a'), isNot(_entry('a', directory: true)));
    });
  });

  group('FileEntryOrder', () {
    test('puts directories before files', () {
      final entries = [_entry('a'), _entry('z', directory: true)];
      entries.sort(FileEntryOrder.compare);
      expect(entries.map((e) => e.name), ['z', 'a']);
    });

    test('sorts names case-insensitively inside each group', () {
      final entries = [
        _entry('b.txt'),
        _entry('A.txt'),
        _entry('c.txt'),
        _entry('Docs', directory: true),
        _entry('apps', directory: true),
      ];
      entries.sort(FileEntryOrder.compare);
      expect(entries.map((e) => e.name), [
        'apps',
        'Docs',
        'A.txt',
        'b.txt',
        'c.txt',
      ]);
    });

    test('keeps names that differ only by case in a stable order', () {
      final lowerFirst = [_entry('a.txt'), _entry('A.txt')]
        ..sort(FileEntryOrder.compare);
      final upperFirst = [_entry('A.txt'), _entry('a.txt')]
        ..sort(FileEntryOrder.compare);
      expect(lowerFirst.map((e) => e.name), ['A.txt', 'a.txt']);
      expect(upperFirst.map((e) => e.name), ['A.txt', 'a.txt']);
    });

    test('treats equal entries as equal', () {
      expect(FileEntryOrder.compare(_entry('a'), _entry('a')), 0);
    });
  });
}
