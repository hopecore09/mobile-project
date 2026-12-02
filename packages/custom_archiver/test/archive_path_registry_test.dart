import 'package:custom_archiver/custom_archiver.dart';
import 'package:custom_archiver/src/format/archive_path_registry.dart';
import 'package:test/test.dart';

typedef _Entry = (String, EntryType);

const _file = EntryType.file;
const _dir = EntryType.directory;

void _registerAll(List<_Entry> entries) {
  final registry = ArchivePathRegistry();
  for (final (path, type) in entries) {
    registry.register(path, type);
  }
}

final _conflict = throwsA(
  isA<ArchiverException>().having(
    (e) => e.code,
    'code',
    ArchiverError.invalidFormat,
  ),
);

void main() {
  group('ArchivePathRegistry accepts', () {
    final accepted = <String, List<_Entry>>{
      'distinct files': [('a.txt', _file), ('b.txt', _file)],
      'directory then its file': [('docs', _dir), ('docs/a.txt', _file)],
      'file then its directory': [('docs/a.txt', _file), ('docs', _dir)],
      'nested directories': [('a', _dir), ('a/b', _dir), ('a/b/c', _file)],
      'similar prefixes': [('ab', _file), ('a/b', _file)],
      'siblings under one parent': [('a/b', _file), ('a/c', _file)],
    };
    accepted.forEach((name, entries) {
      test(name, () => expect(() => _registerAll(entries), returnsNormally));
    });
  });

  group('ArchivePathRegistry rejects', () {
    final rejected = <String, List<_Entry>>{
      'same file twice': [('a.txt', _file), ('a.txt', _file)],
      'same directory twice': [('a', _dir), ('a', _dir)],
      'file and directory with one path': [('a', _file), ('a', _dir)],
      'paths equal ignoring case': [('Photo.JPG', _file), ('photo.jpg', _file)],
      'file used as parent': [('a', _file), ('a/b', _file)],
      'file used as distant parent': [('a', _file), ('a/b/c', _dir)],
      'file added after its child': [('a/b', _file), ('a', _file)],
      'file as parent ignoring case': [('A', _file), ('a/b', _file)],
      'child as parent ignoring case': [('A/b', _file), ('a', _file)],
    };
    rejected.forEach((name, entries) {
      test(name, () => expect(() => _registerAll(entries), _conflict));
    });
  });
}
