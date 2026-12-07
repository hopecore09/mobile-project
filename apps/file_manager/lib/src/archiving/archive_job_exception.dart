class ArchiveJobException implements Exception {
  final String message;

  const ArchiveJobException(this.message);

  @override
  String toString() => 'ArchiveJobException: $message';
}
