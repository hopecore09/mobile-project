import 'package:custom_archiver/custom_archiver.dart';

import 'archive_job_exception.dart';

abstract final class ArchiveErrorMessages {
  static String describe(Object error) {
    return switch (error) {
      ArchiverException(:final code) => forCode(code),
      ArchiveJobException(:final message) => message,
      _ => 'Unexpected error: $error',
    };
  }

  static String forCode(ArchiverError code) {
    return switch (code) {
      ArchiverError.invalidMagic => 'This file is not an HPA archive',
      ArchiverError.unsupportedVersion =>
        'This archive was made by a newer version of the app',
      ArchiverError.truncatedData => 'The archive is incomplete',
      ArchiverError.crcMismatch =>
        'The archive is damaged: a checksum does not match',
      ArchiverError.unsafePath =>
        'The archive contains an unsafe file path and was not extracted',
      ArchiverError.sizeMismatch =>
        'A file size does not match; the file may have changed while packing '
            'or the archive is damaged',
      ArchiverError.invalidFormat =>
        'The archive is damaged or has an invalid format',
      ArchiverError.cancelled => 'The operation was cancelled',
    };
  }
}
