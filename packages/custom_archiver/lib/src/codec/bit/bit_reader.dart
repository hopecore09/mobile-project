import 'dart:typed_data';

import '../../api/archiver_error.dart';
import '../../api/archiver_exception.dart';

class BitReader {
  final Uint8List _data;
  var _index = 0;
  var _buffer = 0;
  var _bitCount = 0;

  BitReader(this._data);

  int get remainingBitCount => _bitCount + 8 * (_data.length - _index);

  int peekBits(int bitCount) {
    _checkBitCount(bitCount);
    if (bitCount == 0) return 0;
    _ensureBits(bitCount);
    return _peek(bitCount);
  }

  int lookBits(int bitCount) {
    _checkBitCount(bitCount);
    if (bitCount == 0) return 0;
    final available = remainingBitCount;
    if (available >= bitCount) {
      _ensureLoaded(bitCount);
      return _peek(bitCount);
    }
    if (available == 0) return 0;
    _ensureLoaded(available);
    return _peek(available) << (bitCount - available);
  }

  int readBits(int bitCount) {
    _checkBitCount(bitCount);
    if (bitCount == 0) return 0;
    _ensureBits(bitCount);
    final value = _peek(bitCount);
    _consume(bitCount);
    return value;
  }

  void skipBits(int bitCount) {
    readBits(bitCount);
  }

  void checkZeroPadding() {
    if (_bitCount >= 8) {
      throw const ArchiverException(
        ArchiverError.invalidFormat,
        'Extra bytes after the bit stream',
      );
    }
    if (_bitCount > 0 && (_buffer & ((1 << _bitCount) - 1)) != 0) {
      throw const ArchiverException(
        ArchiverError.invalidFormat,
        'Non-zero padding bits after the bit stream',
      );
    }
    if (_index < _data.length) {
      throw const ArchiverException(
        ArchiverError.invalidFormat,
        'Extra bytes after the bit stream',
      );
    }
  }

  void _ensureBits(int bitCount) {
    _ensureLoaded(bitCount);
    if (_bitCount < bitCount) {
      throw const ArchiverException(
        ArchiverError.truncatedData,
        'Bit stream ended before the code was complete',
      );
    }
  }

  void _ensureLoaded(int bitCount) {
    while (_bitCount < bitCount && _index < _data.length) {
      _buffer = (_buffer << 8) | _data[_index];
      _index++;
      _bitCount += 8;
    }
  }

  int _peek(int bitCount) =>
      (_buffer >> (_bitCount - bitCount)) & ((1 << bitCount) - 1);

  void _consume(int bitCount) {
    _bitCount -= bitCount;
    _buffer &= (1 << _bitCount) - 1;
  }

  static void _checkBitCount(int bitCount) {
    if (bitCount < 0 || bitCount > 32) {
      throw ArgumentError.value(bitCount, 'bitCount', 'must be in 0..32');
    }
  }
}
