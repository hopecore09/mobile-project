import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import '../api/archive_packer.dart';
import '../api/archive_paths.dart';
import '../api/archive_progress.dart';
import '../api/cancellation_token.dart';
import '../api/entry_type.dart';
import '../api/pack_source.dart';
import '../codec/block/block_encoder.dart';
import '../format/archive_path_registry.dart';
import '../format/block_limits.dart';
import '../format/crc32.dart';
import '../stream/length_check_transformer.dart';
import 'archive_writer.dart';

class HpaPacker implements ArchivePacker {
  final int maxBlockLength;

  const HpaPacker({this.maxBlockLength = BlockLimits.maxBlockLength});

  @override
  Future<void> pack(
    List<PackSource> sources,
    StreamSink<List<int>> output, {
    ArchiveProgressCallback? onProgress,
    CancellationToken? cancellationToken,
  }) async {
    cancellationToken?.throwIfCancelled();
    final registry = ArchivePathRegistry();
    var totalOriginalSize = 0;
    for (final source in sources) {
      ArchivePaths.validate(source.path);
      registry.register(source.path, source.type);
      if (source is FileSource) {
        totalOriginalSize += source.length;
      }
    }
    final writer = ArchiveWriter(output);
    writer.writeHeader(
      entryCount: sources.length,
      totalOriginalSize: totalOriginalSize,
    );
    var entriesCompleted = 0;
    var bytesProcessed = 0;

    void report(String? path) {
      onProgress?.call(
        ArchiveProgress(
          entriesCompleted: entriesCompleted,
          entriesTotal: sources.length,
          bytesProcessed: bytesProcessed,
          bytesTotal: totalOriginalSize,
          currentPath: path,
        ),
      );
    }

    final encoder = BlockEncoder(maxBlockLength: maxBlockLength);
    for (final source in sources) {
      cancellationToken?.throwIfCancelled();
      switch (source) {
        case DirectorySource(:final path):
          writer.writeEntryStart(
            path: path,
            type: EntryType.directory,
            originalSize: 0,
          );
          entriesCompleted++;
          report(path);
        case FileSource(:final path, :final length):
          writer.writeEntryStart(
            path: path,
            type: EntryType.file,
            originalSize: length,
          );
          await _packFile(
            source,
            writer,
            encoder,
            cancellationToken: cancellationToken,
            onBlock: (written) {
              bytesProcessed += written;
              report(path);
            },
          );
          entriesCompleted++;
          report(path);
      }
    }
    writer.writeEnd();
  }

  Future<void> _packFile(
    FileSource source,
    ArchiveWriter writer,
    BlockEncoder encoder, {
    required CancellationToken? cancellationToken,
    required void Function(int written) onBlock,
  }) async {
    final crc = Crc32();
    if (source.length == 0) {
      writer.writeTerminator();
      writer.writeFileCrc(crc.value);
      return;
    }
    final buffer = Uint8List(maxBlockLength);
    var filled = 0;
    await for (final chunk
        in source.open().transform(LengthCheckTransformer(source.length))) {
      var offset = 0;
      while (offset < chunk.length) {
        final take = min(maxBlockLength - filled, chunk.length - offset);
        buffer.setRange(filled, filled + take, chunk, offset);
        filled += take;
        offset += take;
        if (filled == maxBlockLength) {
          cancellationToken?.throwIfCancelled();
          await _writeBlock(writer, encoder, crc, buffer, filled);
          onBlock(filled);
          filled = 0;
        }
      }
    }
    if (filled > 0) {
      cancellationToken?.throwIfCancelled();
      await _writeBlock(writer, encoder, crc, buffer, filled);
      onBlock(filled);
    }
    writer.writeTerminator();
    writer.writeFileCrc(crc.value);
  }

  Future<void> _writeBlock(
    ArchiveWriter writer,
    BlockEncoder encoder,
    Crc32 crc,
    Uint8List buffer,
    int length,
  ) async {
    final block = Uint8List.sublistView(buffer, 0, length);
    crc.add(block);
    writer.writeBlock(encoder.encode(block));
    await writer.flush();
  }
}
