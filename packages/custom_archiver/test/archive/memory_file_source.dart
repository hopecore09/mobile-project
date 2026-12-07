import 'package:custom_archiver/custom_archiver.dart';

class MemoryFileSource extends FileSource {
  @override
  final String path;
  final List<int> content;
  final int _length;

  final int? chunkSize;

  MemoryFileSource(this.path, List<int> content, {int? length, this.chunkSize})
      : content = List<int>.from(content),
        _length = length ?? content.length;

  @override
  int get length => _length;

  @override
  Stream<List<int>> open() {
    if (content.isEmpty) return const Stream.empty();
    final size = chunkSize;
    if (size == null) return Stream<List<int>>.fromIterable([content]);
    return Stream<List<int>>.fromIterable([
      for (var i = 0; i < content.length; i += size)
        content.sublist(
            i, i + size > content.length ? content.length : i + size),
    ]);
  }
}
