import 'dart:io';

import 'package:custom_archiver/custom_archiver.dart';
import 'package:path/path.dart' as p;

import 'local_file_source.dart';

class PackSourceCollector {
  final void Function(String path)? onDirectory;

  const PackSourceCollector({this.onDirectory});

  Future<List<PackSource>> collect(
    String baseDirectory,
    List<String> selectedPaths, {
    CancellationToken? cancellationToken,
  }) async {
    final token = cancellationToken ?? CancellationToken();
    final sources = <PackSource>[];
    for (final path in selectedPaths) {
      token.throwIfCancelled();
      if (!p.isWithin(baseDirectory, path)) {
        throw ArgumentError.value(path, 'selectedPaths', 'is outside the base');
      }
      await _visit(baseDirectory, path, sources, token);
    }
    return sources;
  }

  Future<void> _visit(
    String baseDirectory,
    String path,
    List<PackSource> sources,
    CancellationToken token,
  ) async {
    final type = await FileSystemEntity.type(path, followLinks: false);
    switch (type) {
      case FileSystemEntityType.directory:
        token.throwIfCancelled();
        onDirectory?.call(path);
        token.throwIfCancelled();
        sources.add(DirectorySource(_archivePath(baseDirectory, path)));
        final children =
            await Directory(path)
                  .list(followLinks: false)
                  .map((child) => child.path)
                  .toList()
              ..sort();
        for (final child in children) {
          await _visit(baseDirectory, child, sources, token);
        }
      case FileSystemEntityType.file:
        token.throwIfCancelled();
        await _addFile(_archivePath(baseDirectory, path), path, sources);
      case FileSystemEntityType.link:
        token.throwIfCancelled();
        if (await FileSystemEntity.type(path) == FileSystemEntityType.file) {
          await _addFile(_archivePath(baseDirectory, path), path, sources);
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
