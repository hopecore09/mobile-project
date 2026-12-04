import 'package:custom_archiver/custom_archiver.dart';

class MemoryFileSource extends FileSource {
  @override
  final String path;
  final List<int> content;
  final int _length;

  MemoryFileSource(this.path, List<int> content, {int? length})
      : content = List<int>.from(content),
        _length = length ?? content.length;

  @override
  int get length => _length;

  @override
  Stream<List<int>> open() {
    if (content.isEmpty) return const Stream.empty();
    return Stream<List<int>>.fromIterable([content]);
  }
}
