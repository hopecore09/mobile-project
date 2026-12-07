import 'dart:io';

import 'package:custom_archiver/custom_archiver.dart';
import 'package:path/path.dart' as p;

import 'archive_job_exception.dart';
import 'directory_entry_target.dart';
import 'pack_source_collector.dart';

sealed class ArchiveJob {
  const ArchiveJob();

  Future<void> run({
    required CancellationToken token,
    required ArchiveProgressCallback onProgress,
  });
}

final class PackJob extends ArchiveJob {
  final String baseDirectory;
  final List<String> selectedPaths;
  final String outputPath;

  const PackJob({
    required this.baseDirectory,
    required this.selectedPaths,
    required this.outputPath,
  });

  @override
  Future<void> run({
    required CancellationToken token,
    required ArchiveProgressCallback onProgress,
  }) async {
    final output = File(outputPath);
    if (await FileSystemEntity.type(outputPath, followLinks: false) !=
        FileSystemEntityType.notFound) {
      throw ArchiveJobException('${p.basename(outputPath)} already exists');
    }
    final sources = await const PackSourceCollector().collect(
      baseDirectory,
      selectedPaths,
      cancellationToken: token,
    );
    token.throwIfCancelled();
    final sink = output.openWrite();
    var completed = false;
    try {
      await const HpaPacker().pack(
        sources,
        sink,
        onProgress: onProgress,
        cancellationToken: token,
      );
      await sink.close();
      completed = true;
    } finally {
      if (!completed) await _discard(sink, output);
    }
  }

  static Future<void> _discard(IOSink sink, File output) async {
    try {
      await sink.close();
    } on FileSystemException catch (_) {}
    if (await output.exists()) await output.delete();
  }
}

final class UnpackJob extends ArchiveJob {
  final String archivePath;
  final String destinationDirectory;

  const UnpackJob({
    required this.archivePath,
    required this.destinationDirectory,
  });

  @override
  Future<void> run({
    required CancellationToken token,
    required ArchiveProgressCallback onProgress,
  }) async {
    final destination = Directory(destinationDirectory);
    if (await FileSystemEntity.type(destinationDirectory, followLinks: false) !=
        FileSystemEntityType.notFound) {
      throw ArchiveJobException(
        '${p.basename(destinationDirectory)} already exists',
      );
    }
    await destination.create(recursive: true);
    var completed = false;
    try {
      await const HpaUnpacker().unpack(
        File(archivePath).openRead(),
        DirectoryEntryTarget(destinationDirectory),
        onProgress: onProgress,
        cancellationToken: token,
      );
      completed = true;
    } finally {
      if (!completed && await destination.exists()) {
        await destination.delete(recursive: true);
      }
    }
  }
}
