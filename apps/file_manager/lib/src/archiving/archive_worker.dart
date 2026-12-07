import 'dart:io';
import 'dart:isolate';

import 'package:custom_archiver/custom_archiver.dart';

import 'archive_job_exception.dart';
import 'worker_messages.dart';

Future<void> archiveWorker(WorkerStart start) async {
  final control = ReceivePort();
  final token = CancellationToken();
  control.listen((message) {
    if (message == cancelCommand) token.cancel();
  });
  start.events.send(WorkerReady(control.sendPort));
  try {
    await start.job.run(
      token: token,
      onProgress: (progress) => start.events.send(WorkerProgress.of(progress)),
    );
    start.events.send(const WorkerFinished());
  } on ArchiverException catch (error) {
    start.events.send(WorkerFailed(error.code.name, error.message));
  } on ArchiveJobException catch (error) {
    start.events.send(WorkerFailed(null, error.message));
  } on FileSystemException catch (error) {
    final reason = error.osError?.message ?? error.message;
    final path = error.path;
    start.events.send(
      WorkerFailed(null, path == null ? reason : '$reason: $path'),
    );
  } finally {
    control.close();
  }
}
