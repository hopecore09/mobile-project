class ArchiveProgress {
  final int entriesCompleted;
  final int entriesTotal;
  final int bytesProcessed;
  final int bytesTotal;
  final String? currentPath;

  const ArchiveProgress({
    required this.entriesCompleted,
    required this.entriesTotal,
    required this.bytesProcessed,
    required this.bytesTotal,
    this.currentPath,
  });

  double get fraction {
    if (bytesTotal > 0) return bytesProcessed / bytesTotal;
    if (entriesTotal > 0) return entriesCompleted / entriesTotal;
    return 1.0;
  }
}

typedef ArchiveProgressCallback = void Function(ArchiveProgress progress);
