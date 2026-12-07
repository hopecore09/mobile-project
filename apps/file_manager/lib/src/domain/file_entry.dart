enum FileEntryKind { file, directory }

class FileEntry {
  final String name;
  final String path;
  final FileEntryKind kind;
  final int size;
  final DateTime modified;

  const FileEntry({
    required this.name,
    required this.path,
    required this.kind,
    required this.size,
    required this.modified,
  });

  bool get isDirectory => kind == FileEntryKind.directory;

  @override
  bool operator ==(Object other) =>
      other is FileEntry &&
      other.name == name &&
      other.path == path &&
      other.kind == kind &&
      other.size == size &&
      other.modified == modified;

  @override
  int get hashCode => Object.hash(name, path, kind, size, modified);

  @override
  String toString() => 'FileEntry($path, $kind, $size)';
}
