import 'dart:typed_data';

import '../../api/archiver_error.dart';
import '../../api/archiver_exception.dart';
import 'lz77_limits.dart';

class Lz77BlockWriter {
  final int maxBlockLength;
  final Uint8List _buffer;
  var _position = 0;

  Lz77BlockWriter({required this.maxBlockLength})
      : _buffer = Uint8List(maxBlockLength);

  int get length => _position;

  void writeLiteral(int byte) {
    if (byte < 0 || byte > 0xFF) {
      throw _invalid('literal $byte is not a byte');
    }
    _ensureCapacity(1);
    _buffer[_position] = byte;
    _position++;
  }

  void copyMatch(int length, int offset) {
    if (length < Lz77Limits.minMatchLength ||
        length > Lz77Limits.maxMatchLength) {
      throw _invalid('match length $length is out of range');
    }
    if (offset < Lz77Limits.minOffset || offset > Lz77Limits.maxOffset) {
      throw _invalid('match offset $offset is out of range');
    }
    if (offset > _position) {
      throw _invalid('match offset $offset exceeds $_position decoded bytes');
    }
    _ensureCapacity(length);
    final end = _position + length;
    for (var i = _position; i < end; i++) {
      _buffer[i] = _buffer[i - offset];
    }
    _position = end;
  }

  Uint8List takeBytes() => _buffer.sublist(0, _position);

  void _ensureCapacity(int length) {
    if (_position + length > maxBlockLength) {
      throw _invalid('block exceeds $maxBlockLength bytes');
    }
  }

  static ArchiverException _invalid(String reason) => ArchiverException(
        ArchiverError.invalidFormat,
        'Invalid LZ77 data: $reason',
      );
}
