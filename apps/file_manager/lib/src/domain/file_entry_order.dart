import 'file_entry.dart';

abstract final class FileEntryOrder {
  static int compare(FileEntry a, FileEntry b) {
    if (a.isDirectory != b.isDirectory) return a.isDirectory ? -1 : 1;
    final byLowerCase = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    return byLowerCase != 0 ? byLowerCase : a.name.compareTo(b.name);
  }
}
