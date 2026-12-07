import 'dart:io';

import 'package:path/path.dart' as p;

abstract final class ArchiveNames {
  static const String extension = '.hpa';

  static bool isArchive(String path) =>
      p.extension(path).toLowerCase() == extension;

  static String withExtension(String name) =>
      isArchive(name) ? name : '$name$extension';

  static String suggestedArchiveName(List<String> selectedPaths) {
    if (selectedPaths.length != 1) return 'archive$extension';
    return '${p.basenameWithoutExtension(selectedPaths.single)}$extension';
  }

  static Future<String> freeDestination(
    String directory,
    String archivePath,
  ) async {
    final base = p.basenameWithoutExtension(archivePath);
    var candidate = p.join(directory, base);
    var counter = 2;
    while (await FileSystemEntity.type(candidate, followLinks: false) !=
        FileSystemEntityType.notFound) {
      candidate = p.join(directory, '$base ($counter)');
      counter++;
    }
    return candidate;
  }
}
