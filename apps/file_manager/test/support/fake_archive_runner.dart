import 'dart:async';

import 'package:custom_archiver/custom_archiver.dart';
import 'package:file_manager/src/archiving/archive_task.dart';

class FakeArchiveTask implements ArchiveTask {
  final StreamController<ArchiveProgress> controller =
      StreamController<ArchiveProgress>.broadcast();
  final Completer<void> completer = Completer<void>();
  var cancelled = false;

  @override
  Stream<ArchiveProgress> get progress => controller.stream;

  @override
  Future<void> get done => completer.future;

  @override
  void cancel() => cancelled = true;

  void emit(int bytes, int total, {String? path}) => controller.add(
    ArchiveProgress(
      entriesCompleted: 0,
      entriesTotal: 1,
      bytesProcessed: bytes,
      bytesTotal: total,
      currentPath: path,
    ),
  );

  Future<void> finish([Object? error]) async {
    if (error == null) {
      completer.complete();
    } else {
      completer.completeError(error);
    }
    await controller.close();
  }
}

class FakeArchiveRunner implements ArchiveRunner {
  final List<String> calls = [];
  final List<FakeArchiveTask> tasks = [];

  FakeArchiveTask _next(String call) {
    calls.add(call);
    final task = FakeArchiveTask();
    tasks.add(task);
    return task;
  }

  @override
  ArchiveTask pack({
    required String baseDirectory,
    required List<String> selectedPaths,
    required String outputPath,
  }) => _next('pack $baseDirectory ${selectedPaths.join(',')} $outputPath');

  @override
  ArchiveTask unpack({
    required String archivePath,
    required String destinationDirectory,
  }) => _next('unpack $archivePath $destinationDirectory');
}
