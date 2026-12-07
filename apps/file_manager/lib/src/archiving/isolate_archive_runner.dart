import 'dart:async';
import 'dart:isolate';

import 'package:custom_archiver/custom_archiver.dart';

import 'archive_job_exception.dart';
import 'archive_jobs.dart';
import 'archive_task.dart';
import 'archive_worker.dart';
import 'worker_messages.dart';

class IsolateArchiveRunner implements ArchiveRunner {
  const IsolateArchiveRunner();

  @override
  ArchiveTask pack({
    required String baseDirectory,
    required List<String> selectedPaths,
    required String outputPath,
  }) => IsolateArchiveTask.start(
    PackJob(
      baseDirectory: baseDirectory,
      selectedPaths: selectedPaths,
      outputPath: outputPath,
    ),
  );

  @override
  ArchiveTask unpack({
    required String archivePath,
    required String destinationDirectory,
  }) => IsolateArchiveTask.start(
    UnpackJob(
      archivePath: archivePath,
      destinationDirectory: destinationDirectory,
    ),
  );
}

class IsolateArchiveTask implements ArchiveTask {
  final StreamController<ArchiveProgress> _progress =
      StreamController<ArchiveProgress>.broadcast();
  final Completer<void> _done = Completer<void>();
  final ReceivePort _events = ReceivePort();
  SendPort? _control;
  var _cancelRequested = false;

  IsolateArchiveTask._() {
    _events.listen(_onEvent);
  }

  IsolateArchiveTask.watchEvents() : this._();

  static IsolateArchiveTask start(ArchiveJob job) {
    final task = IsolateArchiveTask._();
    task._spawn(job);
    return task;
  }

  void deliverEvent(Object? message) => _onEvent(message);

  @override
  Stream<ArchiveProgress> get progress => _progress.stream;

  @override
  Future<void> get done => _done.future;

  @override
  void cancel() {
    _cancelRequested = true;
    _control?.send(cancelCommand);
  }

  Future<void> _spawn(ArchiveJob job) async {
    try {
      await Isolate.spawn(
        archiveWorker,
        WorkerStart(job, _events.sendPort),
        onError: _events.sendPort,
        onExit: _events.sendPort,
      );
    } on IsolateSpawnException catch (error) {
      _finish(ArchiveJobException(error.message));
    }
  }

  void _onEvent(Object? message) {
    switch (message) {
      case WorkerReady(:final control):
        _control = control;
        if (_cancelRequested) control.send(cancelCommand);
      case WorkerProgress():
        if (!_progress.isClosed) _progress.add(message.toProgress());
      case WorkerFinished():
        _finish(null);
      case WorkerFailed(:final archiverCode, :final message):
        _finish(
          archiverCode == null
              ? ArchiveJobException(message)
              : ArchiverException(
                  ArchiverError.values.byName(archiverCode),
                  message,
                ),
        );
      case [final Object? error, _]:
        _finish(ArchiveJobException('Archive worker failed: $error'));
      case null:
        _finish(
          const ArchiveJobException('The archive worker stopped unexpectedly'),
        );
    }
  }

  void _finish(Object? error) {
    if (_done.isCompleted) return;
    if (error == null) {
      _done.complete();
    } else {
      _done.completeError(error);
    }
    _events.close();
    _progress.close();
  }
}
