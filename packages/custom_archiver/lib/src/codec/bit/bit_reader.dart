import 'dart:typed_data';

import '../../api/archiver_error.dart';
import '../../api/archiver_exception.dart';

class BitReader {
  final Uint8List _data;
  var _index = 0;
  var _current = 0;
  var _bitsLeft = 0;

  BitReader(this._data);

  int get remainingBitCount => _bitsLeft + 8 * (_data.length - _index);

  int peekBits(int bitCount) {
    _checkBitCount(bitCount);
    if (bitCount == 0) return 0;
    _ensureBits(bitCount);
    final savedIndex = _index;
    final savedCurrent = _current;
    final savedBitsLeft = _bitsLeft;
    final value = _takeBits(bitCount);
    _index = savedIndex;
    _current = savedCurrent;
    _bitsLeft = savedBitsLeft;
    return value;
  }

  int readBits(int bitCount) {
    _checkBitCount(bitCount);
    if (bitCount == 0) return 0;
    _ensureBits(bitCount);
    return _takeBits(bitCount);
  }

  void skipBits(int bitCount) {
    readBits(bitCount);
  }

  void checkZeroPadding() {
    if (_bitsLeft > 0 && (_current & ((1 << _bitsLeft) - 1)) != 0) {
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
    if (remainingBitCount < bitCount) {
      throw const ArchiverException(
        ArchiverError.truncatedData,
        'Bit stream ended before the code was complete',
      );
    }
  }

  int _takeBits(int bitCount) {
    var result = 0;
    var remaining = bitCount;
    while (remaining > 0) {
      if (_bitsLeft == 0) {
        _current = _data[_index];
        _index++;
        _bitsLeft = 8;
      }
      final take = remaining < _bitsLeft ? remaining : _bitsLeft;
      final shift = _bitsLeft - take;
      final bits = (_current >> shift) & ((1 << take) - 1);
      result = (result << take) | bits;
      _bitsLeft -= take;
      remaining -= take;
    }
    return result;
  }

  static void _checkBitCount(int bitCount) {
    if (bitCount < 0 || bitCount > 32) {
      throw ArgumentError.value(bitCount, 'bitCount', 'must be in 0..32');
    }
  }
}
