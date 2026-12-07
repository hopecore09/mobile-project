import 'dart:io';

import 'package:custom_archiver/custom_archiver.dart';
import 'package:path/path.dart' as p;

import 'local_file_source.dart';

class PackSourceCollector {
  const PackSourceCollector();

  Future<List<PackSource>> collect(
    String baseDirectory,
    List<String> selectedPaths,
  ) async {
    final sources = <PackSource>[];
    for (final path in selectedPaths) {
      if (!p.isWithin(baseDirectory, path)) {
        throw ArgumentError.value(path, 'selectedPaths', 'is outside the base');
      }
      await _visit(baseDirectory, path, sources);
    }
    return sources;
  }

  Future<void> _visit(
    String baseDirectory,
    String path,
    List<PackSource> sources,
  ) async {
    final archivePath = _archivePath(baseDirectory, path);
    final type = await FileSystemEntity.type(path, followLinks: false);
    switch (type) {
      case FileSystemEntityType.directory:
        sources.add(DirectorySource(archivePath));
        final children =
            await Directory(path)
                  .list(followLinks: false)
                  .map((child) => child.path)
                  .toList()
              ..sort();
        for (final child in children) {
          await _visit(baseDirectory, child, sources);
        }
      case FileSystemEntityType.file:
        await _addFile(archivePath, path, sources);
      case FileSystemEntityType.link:
        if (await FileSystemEntity.type(path) == FileSystemEntityType.file) {
          await _addFile(archivePath, path, sources);
        }
      default:
        break;
    }
  }

  Future<void> _addFile(
    String archivePath,
    String filePath,
    List<PackSource> sources,
  ) async {
    final stat = await FileStat.stat(filePath);
    sources.add(
      LocalFileSource(path: archivePath, filePath: filePath, length: stat.size),
    );
  }

  String _archivePath(String baseDirectory, String path) =>
      p.posix.joinAll(p.split(p.relative(path, from: baseDirectory)));
}
