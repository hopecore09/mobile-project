import 'dart:convert';

import '../api/archiver_error.dart';
import '../api/archiver_exception.dart';
import '../api/entry_type.dart';

class ArchivePathRegistry {
  final Map<String, EntryType> _entries = {};
  final Set<String> _parents = {};

  void register(String path, EntryType type) {
    final key = _fold(path);
    if (_entries.containsKey(key)) {
      throw _conflict(path, 'path is already in the archive');
    }
    if (type == EntryType.file && _parents.contains(key)) {
      throw _conflict(path, 'file is used as a parent of another entry');
    }
    final ancestors = _ancestorsOf(key);
    for (final ancestor in ancestors) {
      if (_entries[ancestor] == EntryType.file) {
        throw _conflict(path, 'parent is a file');
      }
    }
    _parents.addAll(ancestors);
    _entries[key] = type;
  }

  static String _fold(String path) => path.toLowerCase();

  static List<String> _ancestorsOf(String key) {
    final ancestors = <String>[];
    var end = key.indexOf('/');
    while (end != -1) {
      ancestors.add(key.substring(0, end));
      end = key.indexOf('/', end + 1);
    }
    return ancestors;
  }

  static ArchiverException _conflict(String path, String reason) =>
      ArchiverException(
        ArchiverError.invalidFormat,
        'Conflicting entry path ${jsonEncode(path)}: $reason',
      );
}
