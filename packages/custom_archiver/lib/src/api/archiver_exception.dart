import 'archiver_error.dart';

class ArchiverException implements Exception {
  final ArchiverError code;
  final String message;
  final Object? cause;

  const ArchiverException(this.code, this.message, {this.cause});

  @override
  String toString() {
    final text = 'ArchiverException(${code.name}): $message';
    return cause == null ? text : '$text (cause: $cause)';
  }
}
