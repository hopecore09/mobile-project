import 'dart:convert';
import 'dart:typed_data';

import '../api/archive_paths.dart';
import '../api/archive_progress.dart';
import '../api/archive_unpacker.dart';
import '../api/archiver_error.dart';
import '../api/archiver_exception.dart';
import '../api/cancellation_token.dart';
import '../api/entry_header.dart';
import '../api/entry_target.dart';
import '../api/entry_type.dart';
import '../codec/block/block_decoder.dart';
import '../codec/block/block_frame.dart';
import '../format/archive_path_registry.dart';
import '../format/block_limits.dart';
import '../format/crc32.dart';
import 'archive_header.dart';
import 'archive_layout.dart';
import 'byte_stream_reader.dart';

class HpaUnpacker implements ArchiveUnpacker {
  final int maxBlockLength;

  const HpaUnpacker({this.maxBlockLength = BlockLimits.maxBlockLength});

  @override
  Future<void> unpack(
    Stream<List<int>> input,
    EntryTarget target, {
    ArchiveProgressCallback? onProgress,
    CancellationToken? cancellationToken,
  }) async {
    final reader = ByteStreamReader(input);
    final decoder = BlockDecoder(maxBlockLength: maxBlockLength);
    EntryHeader? openFile;
    try {
      cancellationToken?.throwIfCancelled();
      final header = ArchiveHeader.parse(
        await reader.readExactly(ArchiveLayout.headerSize),
      );
      var entriesCompleted = 0;
      var sizeSum = 0;
      var bytesProcessed = 0;
      final paths = ArchivePathRegistry();

      void report(String? path) {
        onProgress?.call(
          ArchiveProgress(
            entriesCompleted: entriesCompleted,
            entriesTotal: header.entryCount,
            bytesProcessed: bytesProcessed,
            bytesTotal: header.totalOriginalSize,
            currentPath: path,
          ),
        );
      }

      while (true) {
        cancellationToken?.throwIfCancelled();
        final marker = await reader.readByte();
        if (marker == ArchiveLayout.endMarker) {
          if (entriesCompleted != header.entryCount) {
            throw ArchiverException(
              ArchiverError.invalidFormat,
              'Archive has $entriesCompleted entries, expected ${header.entryCount}',
            );
          }
          if (sizeSum != header.totalOriginalSize) {
            throw ArchiverException(
              ArchiverError.sizeMismatch,
              'Entry sizes sum to $sizeSum, expected ${header.totalOriginalSize}',
            );
          }
          if (await reader.hasMore) {
            throw const ArchiverException(
              ArchiverError.invalidFormat,
              'Extra bytes after the archive',
            );
          }
          break;
        }
        if (marker != ArchiveLayout.entryMarker) {
          throw ArchiverException(
            ArchiverError.invalidFormat,
            'Unknown entry marker $marker',
          );
        }
        if (entriesCompleted >= header.entryCount) {
          throw const ArchiverException(
            ArchiverError.invalidFormat,
            'Archive has more entries than entryCount',
          );
        }
        final pathLength = await reader.readUint16();
        final path = _decodePath(await reader.readExactly(pathLength));
        ArchivePaths.validate(path);
        final type = EntryType.fromCode(await reader.readByte());
        final originalSize = await reader.readUint64();
        if (type == EntryType.directory && originalSize != 0) {
          throw const ArchiverException(
            ArchiverError.invalidFormat,
            'Directory entry has a non-zero originalSize',
          );
        }
        if (sizeSum + originalSize > header.totalOriginalSize) {
          throw ArchiverException(
            ArchiverError.sizeMismatch,
            'Entry sizes exceed totalOriginalSize',
          );
        }
        paths.register(path, type);
        if (type == EntryType.directory) {
          await target.createDirectory(EntryHeader.directory(path: path));
          entriesCompleted++;
          report(path);
          continue;
        }
        final entry = EntryHeader.file(path: path, originalSize: originalSize);
        final sink = await target.create(entry);
        openFile = entry;
        final crc = Crc32();
        var decodedSum = 0;
        while (true) {
          cancellationToken?.throwIfCancelled();
          if (await reader.peekUint32() == ArchiveLayout.terminator) {
            await reader.readUint32();
            break;
          }
          final blockHeader = await reader.readExactly(BlockFrame.headerSize);
          final storedLength = ArchiveLayout.readUint32(
            blockHeader,
            BlockFrame.storedLengthOffset,
          );
          final payload = await reader.readExactly(storedLength);
          final framed = Uint8List(blockHeader.length + payload.length)
            ..setRange(0, blockHeader.length, blockHeader)
            ..setRange(blockHeader.length, blockHeader.length + payload.length,
                payload);
          final decoded = decoder.decode(framed);
          decodedSum += decoded.bytes.length;
          crc.add(decoded.bytes);
          sink.add(decoded.bytes);
          bytesProcessed += decoded.bytes.length;
          report(path);
        }
        if (decodedSum != originalSize) {
          throw ArchiverException(
            ArchiverError.sizeMismatch,
            'Decoded $decodedSum bytes, expected $originalSize',
          );
        }
        final expectedCrc = await reader.readUint32();
        if (crc.value != expectedCrc) {
          throw const ArchiverException(
            ArchiverError.crcMismatch,
            'File CRC-32 does not match the restored data',
          );
        }
        await sink.close();
        openFile = null;
        entriesCompleted++;
        sizeSum += originalSize;
        report(path);
      }
    } on Object catch (error, stack) {
      if (openFile != null) {
        try {
          await target.abort(openFile);
        } on Object catch (ignored) {
          final _ = ignored.runtimeType;
        }
      }
      Error.throwWithStackTrace(error, stack);
    } finally {
      await reader.close();
    }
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
