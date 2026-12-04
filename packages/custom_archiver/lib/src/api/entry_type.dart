import 'archiver_error.dart';
import 'archiver_exception.dart';

enum EntryType {
  file(0),

  directory(1);

  final int code;

  const EntryType(this.code);

  static EntryType fromCode(int code) {
    for (final type in values) {
      if (type.code == code) return type;
    }
    throw ArchiverException(
      ArchiverError.invalidFormat,
      'Unknown entry type $code',
    );
  }
}
