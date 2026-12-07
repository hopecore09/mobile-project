import '../domain/file_entry.dart';

abstract interface class FileSystemRepository {
  Future<List<FileEntry>> list(String directoryPath);
}
