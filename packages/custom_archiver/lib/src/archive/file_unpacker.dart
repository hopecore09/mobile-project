import 'dart:async';
import 'dart:typed_data';

import '../api/archiver_error.dart';
import '../api/archiver_exception.dart';
import '../api/cancellation_token.dart';
import '../api/entry_header.dart';
import '../codec/block/block_decoder.dart';
import '../codec/block/block_frame.dart';
import '../format/crc32.dart';
import 'archive_layout.dart';
import 'byte_stream_reader.dart';
import 'unpack_progress.dart';

class FileUnpacker {
  final ByteStreamReader reader;
  final BlockDecoder decoder;
  final UnpackProgress progress;
  final CancellationToken? cancellationToken;

  const FileUnpacker({
    required this.reader,
    required this.decoder,
    required this.progress,
    this.cancellationToken,
  });

  Future<void> unpack(EntryHeader entry, StreamSink<List<int>> sink) async {
    final crc = Crc32();
    var decodedSum = 0;
    while (!await _atTerminator()) {
      cancellationToken?.throwIfCancelled();
      final bytes = await _readBlock();
      decodedSum += bytes.length;
      crc.add(bytes);
      sink.add(bytes);
      progress.addBytes(bytes.length, entry.path);
    }
    await reader.readUint32();
    if (decodedSum != entry.originalSize) {
      throw ArchiverException(
        ArchiverError.sizeMismatch,
        'Decoded $decodedSum bytes, expected ${entry.originalSize}',
      );
    }
    if (crc.value != await reader.readUint32()) {
      throw const ArchiverException(
        ArchiverError.crcMismatch,
        'File CRC-32 does not match the restored data',
      );
    }
    await sink.close();
  }

  Future<bool> _atTerminator() async =>
      await reader.peekUint32() == ArchiveLayout.terminator;

  Future<Uint8List> _readBlock() async {
    final headerBytes = await reader.readExactly(BlockFrame.headerSize);
    final header = BlockFrame.readHeader(headerBytes);
    header.validate(decoder.maxBlockLength);
    final payload = await reader.readExactly(header.storedLength);
    final framed = Uint8List(headerBytes.length + payload.length)
      ..setRange(0, headerBytes.length, headerBytes)
      ..setRange(
          headerBytes.length, headerBytes.length + payload.length, payload);
    return decoder.decode(framed).bytes;
  }
}
