import 'dart:typed_data';

class BitWriter {
  final BytesBuilder _bytes = BytesBuilder(copy: false);
  var _current = 0;
  var _filled = 0;

  void writeBits(int value, int bitCount) {
    _checkBitCount(bitCount);
    if (value < 0 || value >= (1 << bitCount)) {
      throw ArgumentError.value(
        value,
        'value',
        'must be in 0..${(1 << bitCount) - 1}',
      );
    }
    var remaining = bitCount;
    while (remaining > 0) {
      final space = 8 - _filled;
      final take = remaining < space ? remaining : space;
      final bits = (value >> (remaining - take)) & ((1 << take) - 1);
      _current |= bits << (space - take);
      _filled += take;
      remaining -= take;
      if (_filled == 8) {
        _bytes.addByte(_current);
        _current = 0;
        _filled = 0;
      }
    }
  }

  Uint8List takeBytes() {
    if (_filled > 0) {
      _bytes.addByte(_current);
      _current = 0;
      _filled = 0;
    }
    return Uint8List.fromList(_bytes.takeBytes());
  }

  static void _checkBitCount(int bitCount) {
    if (bitCount < 0 || bitCount > 32) {
      throw ArgumentError.value(bitCount, 'bitCount', 'must be in 0..32');
    }
  }
}
