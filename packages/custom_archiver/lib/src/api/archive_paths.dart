import 'dart:convert';

import 'archiver_error.dart';
import 'archiver_exception.dart';

abstract final class ArchivePaths {
  static const int maxLengthInBytes = 0xFFFF;

  static final RegExp _drivePrefix = RegExp(r'^[A-Za-z]:');

  static String validate(String path) {
    if (path.isEmpty) {
      throw _unsafe(path, 'path is empty');
    }
    if (utf8.encode(path).length > maxLengthInBytes) {
      throw _unsafe(path, 'path is longer than $maxLengthInBytes bytes');
    }
    _checkCharacters(path);
    if (path.startsWith('/')) {
      throw _unsafe(path, 'path is absolute');
    }
    if (_drivePrefix.hasMatch(path)) {
      throw _unsafe(path, 'path starts with a drive letter');
    }
    _checkSegments(path);
    return path;
  }

  static void _checkCharacters(String path) {
    for (final unit in path.codeUnits) {
      if (unit < 0x20 || unit == 0x7F) {
        throw _unsafe(path, 'path contains a control character');
      }
      if (unit == 0x5C) {
        throw _unsafe(path, r'path contains "\"');
      }
    }
  }

  static void _checkSegments(String path) {
    for (final segment in path.split('/')) {
      if (segment.isEmpty) {
        throw _unsafe(path, 'path has an empty segment');
      }
      if (segment == '.' || segment == '..') {
        throw _unsafe(path, 'path has a "$segment" segment');
      }
    }
  }

  static ArchiverException _unsafe(String path, String reason) =>
      ArchiverException(ArchiverError.unsafePath,
          'Unsafe entry path ${jsonEncode(path)}: $reason');
}
