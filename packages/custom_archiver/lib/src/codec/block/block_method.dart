import '../../api/archiver_error.dart';
import '../../api/archiver_exception.dart';

enum BlockMethod {
  stored(0),
  compressed(1);

  final int code;

  const BlockMethod(this.code);

  static BlockMethod fromCode(int code) {
    for (final method in values) {
      if (method.code == code) return method;
    }
    throw ArchiverException(
      ArchiverError.invalidFormat,
      'Unknown block method $code',
    );
  }
}
