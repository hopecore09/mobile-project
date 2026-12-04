import 'dart:typed_data';

import '../api/archiver_error.dart';
import '../api/archiver_exception.dart';
import 'archive_layout.dart';

class ArchiveHeader {
  final int entryCount;
  final int totalOriginalSize;

  const ArchiveHeader({
    required this.entryCount,
    required this.totalOriginalSize,
  });

  static ArchiveHeader parse(Uint8List bytes) {
    if (bytes.length < ArchiveLayout.headerSize) {
      throw const ArchiverException(
        ArchiverError.truncatedData,
        'Archive header is truncated',
      );
    }
    if (!ArchiveLayout.hasMagic(bytes)) {
      throw const ArchiverException(
        ArchiverError.invalidMagic,
        'Archive does not start with HPA1',
      );
    }
    final version = bytes[ArchiveLayout.versionOffset];
    if (version != ArchiveLayout.version) {
      throw ArchiverException(
        ArchiverError.unsupportedVersion,
        'Unsupported archive version $version',
      );
    }
    return ArchiveHeader(
      entryCount:
          ArchiveLayout.readUint32(bytes, ArchiveLayout.entryCountOffset),
      totalOriginalSize: ArchiveLayout.readUint64(
        bytes,
        ArchiveLayout.totalOriginalSizeOffset,
      ),
    );
  }
}
