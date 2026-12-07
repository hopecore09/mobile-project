import 'dart:isolate';

import 'package:custom_archiver/custom_archiver.dart';

import 'archive_jobs.dart';

const String cancelCommand = 'cancel';

final class WorkerStart {
  final ArchiveJob job;
  final SendPort events;

  const WorkerStart(this.job, this.events);
}

sealed class WorkerEvent {
  const WorkerEvent();
}

final class WorkerReady extends WorkerEvent {
  final SendPort control;

  const WorkerReady(this.control);
}

final class WorkerProgress extends WorkerEvent {
  final int entriesCompleted;
  final int entriesTotal;
  final int bytesProcessed;
  final int bytesTotal;
  final String? currentPath;

  WorkerProgress.of(ArchiveProgress progress)
    : entriesCompleted = progress.entriesCompleted,
      entriesTotal = progress.entriesTotal,
      bytesProcessed = progress.bytesProcessed,
      bytesTotal = progress.bytesTotal,
      currentPath = progress.currentPath;

  ArchiveProgress toProgress() => ArchiveProgress(
    entriesCompleted: entriesCompleted,
    entriesTotal: entriesTotal,
    bytesProcessed: bytesProcessed,
    bytesTotal: bytesTotal,
    currentPath: currentPath,
  );
}

final class WorkerFinished extends WorkerEvent {
  const WorkerFinished();
}

final class WorkerFailed extends WorkerEvent {
  final String? archiverCode;
  final String message;

  const WorkerFailed(this.archiverCode, this.message);
}
