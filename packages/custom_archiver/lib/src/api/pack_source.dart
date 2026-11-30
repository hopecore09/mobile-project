import 'entry_type.dart';

sealed class PackSource {
  const PackSource();

  String get path;

  EntryType get type;
}

abstract class FileSource extends PackSource {
  const FileSource();

  @override
  EntryType get type => EntryType.file;

  int get length;

  Stream<List<int>> open();
}

final class DirectorySource extends PackSource {
  @override
  final String path;

  const DirectorySource(this.path);

  @override
  EntryType get type => EntryType.directory;
}
