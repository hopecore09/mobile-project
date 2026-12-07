import 'dart:io';

import 'package:custom_archiver/custom_archiver.dart';
import 'package:file_manager/src/archiving/archive_error_messages.dart';
import 'package:file_manager/src/archiving/archive_job_exception.dart';
import 'package:file_manager/src/archiving/archive_names.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  group('ArchiveErrorMessages', () {
    test('gives every archiver error code its own readable message', () {
      final messages = ArchiverError.values.map(ArchiveErrorMessages.forCode);
      expect(messages.toSet(), hasLength(ArchiverError.values.length));
      expect(messages.every((m) => m.isNotEmpty), isTrue);
    });

    test('describes archiver and job exceptions', () {
      expect(
        ArchiveErrorMessages.describe(
          const ArchiverException(ArchiverError.crcMismatch, 'raw'),
        ),
        'The archive is damaged: a checksum does not match',
      );
      expect(
        ArchiveErrorMessages.describe(
          const ArchiveJobException('a.hpa already exists'),
        ),
        'a.hpa already exists',
      );
    });
  });

  group('ArchiveNames', () {
    test('adds the .hpa extension and suggests names', () {
      expect(ArchiveNames.withExtension('photos'), 'photos.hpa');
      expect(ArchiveNames.withExtension('photos.HPA'), 'photos.HPA');
      expect(ArchiveNames.isArchive('/a/b.hpa'), isTrue);
      expect(ArchiveNames.isArchive('/a/b.zip'), isFalse);
      expect(ArchiveNames.suggestedArchiveName(['/a/notes.txt']), 'notes.hpa');
      expect(
        ArchiveNames.suggestedArchiveName(['/a/x', '/a/y']),
        'archive.hpa',
      );
    });

    test('finds a free destination folder for unpacking', () async {
      final root = await Directory.systemTemp.createTemp('names_test_');
      addTearDown(() => root.delete(recursive: true));
      final archive = p.join(root.path, 'photos.hpa');
      expect(
        await ArchiveNames.freeDestination(root.path, archive),
        p.join(root.path, 'photos'),
      );
      await Directory(p.join(root.path, 'photos')).create();
      await Directory(p.join(root.path, 'photos (2)')).create();
      expect(
        await ArchiveNames.freeDestination(root.path, archive),
        p.join(root.path, 'photos (3)'),
      );
    });
  });
}
