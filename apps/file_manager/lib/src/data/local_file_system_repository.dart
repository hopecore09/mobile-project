import 'dart:io';

import 'package:path/path.dart' as p;

import '../domain/file_entry.dart';
import '../domain/file_entry_order.dart';
import 'file_listing_exception.dart';
import 'file_system_repository.dart';

class LocalFileSystemRepository implements FileSystemRepository {
  const LocalFileSystemRepository();

  @override
  Future<List<FileEntry>> list(String directoryPath) async {
    final entries = <FileEntry>[];
    try {
      await for (final entity in Directory(
        directoryPath,
      ).list(followLinks: false)) {
        final entry = await _toEntry(entity);
        if (entry != null) entries.add(entry);
      }
    } on FileSystemException catch (error) {
      throw FileListingException(directoryPath, error.message, cause: error);
    }
    entries.sort(FileEntryOrder.compare);
    return entries;
  }

  Future<FileEntry?> _toEntry(FileSystemEntity entity) async {
    final stat = await entity.stat();
    final isDirectory = stat.type == FileSystemEntityType.directory;
    final isFile =
        stat.type == FileSystemEntityType.file && !_isDevice(stat.mode);
    if (!isDirectory && !isFile) return null;
    return FileEntry(
      name: p.basename(entity.path),
      path: entity.path,
      kind: isDirectory ? FileEntryKind.directory : FileEntryKind.file,
      size: isDirectory ? 0 : stat.size,
      modified: stat.modified,
    );
  }

  static bool _isDevice(int mode) {
    final type = mode & _fileTypeMask;
    return type == _characterDevice || type == _blockDevice;
  }

  static const int _fileTypeMask = 0xF000;
  static const int _characterDevice = 0x2000;
  static const int _blockDevice = 0x6000;
}
