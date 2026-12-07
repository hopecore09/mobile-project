import 'dart:async';
import 'dart:typed_data';

import '../api/archiver_error.dart';
import '../api/archiver_exception.dart';
import '../api/cancellation_token.dart';
import '../api/entry_header.dart';
import '../codec/block/block_decoder.dart';
import '../codec/block/block_frame.dart';
import '../format/crc32.dart';
import '../stream/sink_flush.dart';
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
      final bytes = await _readBlock(entry.originalSize - decodedSum);
      decodedSum += bytes.length;
      crc.add(bytes);
      sink.add(bytes);
      await SinkFlush.flush(sink);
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

  Future<Uint8List> _readBlock(int remaining) async {
    final header = BlockFrame.readHeader(
      await reader.readExactly(BlockFrame.headerSize),
    );
    header.validate(decoder.maxBlockLength);
    if (header.originalLength > remaining) {
      throw const ArchiverException(
        ArchiverError.sizeMismatch,
        'Block data exceeds the originalSize of the entry',
      );
    }
    final payload = await reader.readExactly(header.storedLength);
    return decoder.decodePayload(header, payload);
  }
}
