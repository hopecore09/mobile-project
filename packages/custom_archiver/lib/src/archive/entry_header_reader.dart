import 'dart:convert';
import 'dart:typed_data';

import '../api/archive_paths.dart';
import '../api/archiver_error.dart';
import '../api/archiver_exception.dart';
import '../api/entry_header.dart';
import '../api/entry_type.dart';
import 'byte_stream_reader.dart';

class EntryHeaderReader {
  final ByteStreamReader _reader;

  const EntryHeaderReader(this._reader);

  Future<EntryHeader> read() async {
    final pathLength = await _reader.readUint16();
    final path = _decodePath(await _reader.readExactly(pathLength));
    ArchivePaths.validate(path);
    final type = EntryType.fromCode(await _reader.readByte());
    final originalSize = await _reader.readUint64();
    if (type == EntryType.directory) {
      if (originalSize != 0) {
        throw const ArchiverException(
          ArchiverError.invalidFormat,
          'Directory entry has a non-zero originalSize',
        );
      }
      return EntryHeader.directory(path: path);
    }
    return EntryHeader.file(path: path, originalSize: originalSize);
  }

  static String _decodePath(Uint8List bytes) {
    try {
      return utf8.decode(bytes);
    } on FormatException catch (error) {
      throw ArchiverException(
        ArchiverError.invalidFormat,
        'Entry path is not valid UTF-8',
        cause: error,
      );
    }
  }
}
