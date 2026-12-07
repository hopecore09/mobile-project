abstract interface class FileOperations {
  Future<void> createDirectory(String parentPath, String name);

  Future<void> rename(String path, String newName);

  Future<void> delete(String path);

  Future<void> copy(String sourcePath, String targetDirectory);

  Future<void> move(String sourcePath, String targetDirectory);
}
