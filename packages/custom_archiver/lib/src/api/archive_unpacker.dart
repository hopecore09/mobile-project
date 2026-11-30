import 'archive_progress.dart';
import 'cancellation_token.dart';
import 'entry_target.dart';

abstract interface class ArchiveUnpacker {
  Future<void> unpack(
    Stream<List<int>> input,
    EntryTarget target, {
    ArchiveProgressCallback? onProgress,
    CancellationToken? cancellationToken,
  });
}
