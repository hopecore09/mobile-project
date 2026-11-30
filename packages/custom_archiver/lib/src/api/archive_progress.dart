class ArchiveProgress {
  final int entriesCompleted;
  final int? entriesTotal;
  final int bytesProcessed;
  final int? bytesTotal;
  final String? currentPath;

  const ArchiveProgress({
    required this.entriesCompleted,
    required this.bytesProcessed,
    this.entriesTotal,
    this.bytesTotal,
    this.currentPath,
  });

  double? get fraction {
    final total = bytesTotal;
    if (total == null) return null;
    if (total == 0) return entriesCompleted == entriesTotal ? 1.0 : 0.0;
    return bytesProcessed / total;
  }
}

typedef ArchiveProgressCallback = void Function(ArchiveProgress progress);
