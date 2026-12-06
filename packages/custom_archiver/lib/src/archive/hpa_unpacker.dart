import '../api/archive_progress.dart';
import '../api/archive_unpacker.dart';
import '../api/archiver_error.dart';
import '../api/archiver_exception.dart';
import '../api/cancellation_token.dart';
import '../api/entry_header.dart';
import '../api/entry_target.dart';
import '../api/entry_type.dart';
import '../codec/block/block_decoder.dart';
import '../format/archive_path_registry.dart';
import '../format/block_limits.dart';
import 'archive_header.dart';
import 'archive_layout.dart';
import 'byte_stream_reader.dart';
import 'entry_header_reader.dart';
import 'file_unpacker.dart';
import 'unpack_progress.dart';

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
    EntryHeader? openFile;
    try {
      cancellationToken?.throwIfCancelled();
      final header = await _readHeader(reader);
      final progress = UnpackProgress(header, onProgress);
      final entryHeaders = EntryHeaderReader(reader);
      final files = FileUnpacker(
        reader: reader,
        decoder: BlockDecoder(maxBlockLength: maxBlockLength),
        progress: progress,
        cancellationToken: cancellationToken,
      );
      final paths = ArchivePathRegistry();
      while (true) {
        cancellationToken?.throwIfCancelled();
        final marker = await reader.readByte();
        if (marker == ArchiveLayout.endMarker) {
          await _finish(reader, progress);
          return;
        }
        if (marker != ArchiveLayout.entryMarker) {
          throw ArchiverException(
            ArchiverError.invalidFormat,
            'Unknown entry marker $marker',
          );
        }
        progress.checkCanStartEntry();
        final entry = await entryHeaders.read();
        progress.checkFits(entry.originalSize);
        paths.register(entry.path, entry.type);
        if (entry.type == EntryType.directory) {
          await target.createDirectory(entry);
          progress.completeEntry(0, entry.path);
          continue;
        }
        final sink = await target.create(entry);
        openFile = entry;
        await files.unpack(entry, sink);
        openFile = null;
        progress.completeEntry(entry.originalSize, entry.path);
      }
    } on Object catch (error, stack) {
      if (openFile != null) await _abortQuietly(target, openFile);
      Error.throwWithStackTrace(error, stack);
    } finally {
      await reader.close();
    }
  }

  static Future<ArchiveHeader> _readHeader(ByteStreamReader reader) async =>
      ArchiveHeader.parse(await reader.readExactly(ArchiveLayout.headerSize));

  static Future<void> _finish(
    ByteStreamReader reader,
    UnpackProgress progress,
  ) async {
    progress.checkComplete();
    if (await reader.hasMore) {
      throw const ArchiverException(
        ArchiverError.invalidFormat,
        'Extra bytes after the archive',
      );
    }
  }

  static Future<void> _abortQuietly(
    EntryTarget target,
    EntryHeader entry,
  ) async {
    try {
      await target.abort(entry);
    } on Object catch (ignored) {
      final _ = ignored.runtimeType;
    }
  }
}
