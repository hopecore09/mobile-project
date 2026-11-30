import 'dart:async';

import 'archive_progress.dart';
import 'cancellation_token.dart';
import 'pack_source.dart';

abstract interface class ArchivePacker {
  Future<void> pack(
    List<PackSource> sources,
    StreamSink<List<int>> output, {
    ArchiveProgressCallback? onProgress,
    CancellationToken? cancellationToken,
  });
}
