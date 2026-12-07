import 'package:custom_archiver/custom_archiver.dart';

abstract interface class ArchiveTask {
  Stream<ArchiveProgress> get progress;

  Future<void> get done;

  void cancel();
}

abstract interface class ArchiveRunner {
  ArchiveTask pack({
    required String baseDirectory,
    required List<String> selectedPaths,
    required String outputPath,
  });

  ArchiveTask unpack({
    required String archivePath,
    required String destinationDirectory,
  });
}
