import 'dart:async';

import 'package:file_manager/src/data/file_listing_exception.dart';
import 'package:file_manager/src/data/file_system_repository.dart';
import 'package:file_manager/src/domain/file_entry.dart';
import 'package:file_manager/src/domain/file_entry_order.dart';

class FakeFileSystemRepository implements FileSystemRepository {
  final Map<String, List<FileEntry>> directories;
  final Set<String> failing = {};
  final List<String> listed = [];
  Completer<void>? gate;

  FakeFileSystemRepository(this.directories);

  @override
  Future<List<FileEntry>> list(String directoryPath) async {
    listed.add(directoryPath);
    final pending = gate;
    if (pending != null) await pending.future;
    if (failing.contains(directoryPath)) {
      throw FileListingException(directoryPath, 'Permission denied');
    }
    final entries = directories[directoryPath];
    if (entries == null) {
      throw FileListingException(directoryPath, 'No such directory');
    }
    return [...entries]..sort(FileEntryOrder.compare);
  }
}

FileEntry fakeDirectory(String path) => FileEntry(
  name: path.split('/').last,
  path: path,
  kind: FileEntryKind.directory,
  size: 0,
  modified: DateTime.utc(2026, 12, 7),
);

FileEntry fakeFile(String path, {int size = 10}) => FileEntry(
  name: path.split('/').last,
  path: path,
  kind: FileEntryKind.file,
  size: size,
  modified: DateTime.utc(2026, 12, 7),
);
