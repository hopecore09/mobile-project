class FileListingException implements Exception {
  final String path;
  final String message;
  final Object? cause;

  const FileListingException(this.path, this.message, {this.cause});

  @override
  String toString() => 'FileListingException($path): $message';
}
