import 'dart:io';

import 'package:custom_archiver/custom_archiver.dart';

class LocalFileSource extends FileSource {
  @override
  final String path;
  final String filePath;
  @override
  final int length;

  const LocalFileSource({
    required this.path,
    required this.filePath,
    required this.length,
  });

  @override
  Stream<List<int>> open() => File(filePath).openRead();
}
