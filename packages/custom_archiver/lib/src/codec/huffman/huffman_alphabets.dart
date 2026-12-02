abstract final class LitLenAlphabet {
  static const int size = 513;
  static const int endOfBlock = 256;
  static const int minMatchLength = 3;
  static const int maxMatchLength = 258;

  static int symbolForLength(int length) => length + 254;

  static int lengthOf(int symbol) => symbol - 254;
}

abstract final class DistAlphabet {
  static const int size = 16;
  static const int minOffset = 1;
  static const int maxOffset = 32768;

  static int extraBitCount(int code) {
    _checkCode(code);
    return code < 2 ? 0 : code - 1;
  }

  static int baseOffset(int code) {
    _checkCode(code);
    if (code == 0) return 1;
    if (code == 1) return 2;
    return (1 << (code - 1)) + 1;
  }

  static int decodeOffset(int code, int extra) {
    final bits = extraBitCount(code);
    if (extra < 0 || extra >= 1 << bits) {
      throw ArgumentError.value(extra, 'extra', 'does not fit in $bits bits');
    }
    return baseOffset(code) + extra;
  }

  static (int code, int extra) encodeOffset(int offset) {
    if (offset < minOffset || offset > maxOffset) {
      throw ArgumentError.value(
        offset,
        'offset',
        'must be in $minOffset..$maxOffset',
      );
    }
    if (offset == 1) return (0, 0);
    if (offset == 2) return (1, 0);
    final code = (offset - 1).bitLength;
    return (code, offset - baseOffset(code));
  }

  static void _checkCode(int code) {
    if (code < 0 || code >= size) {
      throw ArgumentError.value(code, 'code', 'must be in 0..${size - 1}');
    }
  }
}
