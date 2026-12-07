class FileOperationException implements Exception {
  final String message;
  final Object? cause;

  const FileOperationException(this.message, {this.cause});

  @override
  String toString() => 'FileOperationException: $message';
}
