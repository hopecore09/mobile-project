import 'dart:async';

import '../api/archiver_error.dart';
import '../api/archiver_exception.dart';

class LengthCheckTransformer
    extends StreamTransformerBase<List<int>, List<int>> {
  final int expectedLength;

  const LengthCheckTransformer(this.expectedLength);

  @override
  Stream<List<int>> bind(Stream<List<int>> stream) async* {
    var received = 0;
    await for (final chunk in stream) {
      received += chunk.length;
      if (received > expectedLength) {
        throw _mismatch('more than');
      }
      yield chunk;
    }
    if (received != expectedLength) {
      throw _mismatch('only $received of');
    }
  }

  ArchiverException _mismatch(String actual) => ArchiverException(
        ArchiverError.sizeMismatch,
        'Source produced $actual $expectedLength expected bytes',
      );
}
