import 'entry_type.dart';

class EntryHeader {
  final String path;
  final EntryType type;
  final int originalSize;

  const EntryHeader.file({required this.path, required this.originalSize})
      : type = EntryType.file;

  const EntryHeader.directory({required this.path})
      : type = EntryType.directory,
        originalSize = 0;
}
