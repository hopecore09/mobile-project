import 'dart:typed_data';

import '../../api/archiver_error.dart';
import '../../api/archiver_exception.dart';
import 'lz77_limits.dart';
import 'lz77_token.dart';

class Lz77Decoder {
  const Lz77Decoder();

  Uint8List decode(Iterable<Lz77Token> tokens) {
    final output = Uint8List(Lz77Limits.maxBlockLength);
    var position = 0;
    for (final token in tokens) {
      position = switch (token) {
        Lz77Literal(:final byte) => _writeLiteral(output, position, byte),
        Lz77Match(:final length, :final offset) =>
          _copyMatch(output, position, length, offset),
      };
    }
    return Uint8List.fromList(Uint8List.sublistView(output, 0, position));
  }

  int _writeLiteral(Uint8List output, int position, int byte) {
    if (byte < 0 || byte > 0xFF) {
      throw _invalid('literal $byte is not a byte');
    }
    _ensureCapacity(position, 1);
    output[position] = byte;
    return position + 1;
  }

  int _copyMatch(Uint8List output, int position, int length, int offset) {
    if (length < Lz77Limits.minMatchLength ||
        length > Lz77Limits.maxMatchLength) {
      throw _invalid('match length $length is out of range');
    }
    if (offset < Lz77Limits.minOffset || offset > Lz77Limits.maxOffset) {
      throw _invalid('match offset $offset is out of range');
    }
    if (offset > position) {
      throw _invalid('match offset $offset exceeds $position decoded bytes');
    }
    _ensureCapacity(position, length);
    final end = position + length;
    for (var i = position; i < end; i++) {
      output[i] = output[i - offset];
    }
    return end;
  }

  void _ensureCapacity(int position, int length) {
    if (position + length > Lz77Limits.maxBlockLength) {
      throw _invalid('block exceeds ${Lz77Limits.maxBlockLength} bytes');
    }
  }

  ArchiverException _invalid(String reason) => ArchiverException(
      ArchiverError.invalidFormat, 'Invalid LZ77 data: $reason');
}
