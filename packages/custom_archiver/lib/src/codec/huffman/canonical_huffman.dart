import '../../api/archiver_error.dart';
import '../../api/archiver_exception.dart';
import '../bit/bit_reader.dart';
import '../bit/bit_writer.dart';
import 'huffman_code_lengths.dart';

class CanonicalHuffman {
  final List<int> lengths;
  final List<int> _codes;
  final int _maxBits;
  final List<int> _decodeSymbols;
  final List<int> _decodeLengths;

  CanonicalHuffman._(
    this.lengths,
    this._codes,
    this._maxBits,
    this._decodeSymbols,
    this._decodeLengths,
  );

  factory CanonicalHuffman.fromFrequencies(
    List<int> frequencies, {
    int maxCodeLength = HuffmanCodeLengths.maxLength,
    bool allowEmpty = false,
  }) =>
      CanonicalHuffman.fromLengths(
        HuffmanCodeLengths.fromFrequencies(
          frequencies,
          maxCodeLength: maxCodeLength,
        ),
        allowEmpty: allowEmpty,
      );

  factory CanonicalHuffman.fromLengths(
    List<int> lengths, {
    bool allowEmpty = false,
  }) {
    final copy = List<int>.from(lengths);
    _validate(copy, allowEmpty: allowEmpty);
    final codes = List<int>.filled(copy.length, -1);
    final order = <int>[
      for (var symbol = 0; symbol < copy.length; symbol++)
        if (copy[symbol] > 0) symbol,
    ]..sort((a, b) {
        final byLength = copy[a].compareTo(copy[b]);
        return byLength != 0 ? byLength : a.compareTo(b);
      });
    if (order.isNotEmpty) {
      var code = 0;
      var prevLength = copy[order.first];
      for (final symbol in order) {
        final length = copy[symbol];
        if (symbol != order.first) {
          code = (code + 1) << (length - prevLength);
          prevLength = length;
        }
        codes[symbol] = code;
      }
    }
    final table = _buildDecodeTable(copy, codes);
    return CanonicalHuffman._(copy, codes, table.$1, table.$2, table.$3);
  }

  int codeOf(int symbol) => _codes[symbol];

  void encode(BitWriter writer, int symbol) {
    final length = lengths[symbol];
    if (length == 0) {
      throw ArgumentError.value(symbol, 'symbol', 'is not in the Huffman tree');
    }
    writer.writeBits(_codes[symbol], length);
  }

  int decode(BitReader reader) {
    if (_maxBits == 0) {
      throw const ArchiverException(
        ArchiverError.invalidFormat,
        'Huffman tree has no symbols',
      );
    }
    final available = reader.remainingBitCount;
    if (available == 0) {
      throw const ArchiverException(
        ArchiverError.truncatedData,
        'Bit stream ended before a Huffman symbol',
      );
    }
    final peek = available < _maxBits ? available : _maxBits;
    final key = reader.peekBits(peek) << (_maxBits - peek);
    final length = _decodeLengths[key];
    if (length == 0) {
      throw const ArchiverException(
        ArchiverError.invalidFormat,
        'Invalid Huffman code',
      );
    }
    if (length > available) {
      throw const ArchiverException(
        ArchiverError.truncatedData,
        'Bit stream ended before a Huffman symbol',
      );
    }
    reader.skipBits(length);
    return _decodeSymbols[key];
  }

  static (int, List<int>, List<int>) _buildDecodeTable(
    List<int> lengths,
    List<int> codes,
  ) {
    var maxBits = 0;
    for (final length in lengths) {
      if (length > maxBits) maxBits = length;
    }
    final size = maxBits == 0 ? 0 : 1 << maxBits;
    final symbols = List<int>.filled(size, 0);
    final codeLengths = List<int>.filled(size, 0);
    for (var symbol = 0; symbol < lengths.length; symbol++) {
      final length = lengths[symbol];
      if (length == 0) continue;
      final fill = 1 << (maxBits - length);
      final base = codes[symbol] << (maxBits - length);
      for (var i = 0; i < fill; i++) {
        symbols[base + i] = symbol;
        codeLengths[base + i] = length;
      }
    }
    return (maxBits, symbols, codeLengths);
  }

  static void _validate(List<int> lengths, {required bool allowEmpty}) {
    var used = 0;
    var kraftNumerator = 0;
    var single = -1;
    for (var symbol = 0; symbol < lengths.length; symbol++) {
      final length = lengths[symbol];
      if (length < 0 || length > HuffmanCodeLengths.maxLength) {
        throw _invalid('code length $length is out of range');
      }
      if (length == 0) continue;
      used++;
      single = symbol;
      kraftNumerator += 1 << (HuffmanCodeLengths.maxLength - length);
    }
    if (used == 0) {
      if (allowEmpty) return;
      throw _invalid('Huffman table is empty');
    }
    if (used == 1) {
      if (lengths[single] != 1) {
        throw _invalid('a single-symbol table must use code length 1');
      }
      return;
    }
    if (kraftNumerator != 1 << HuffmanCodeLengths.maxLength) {
      throw _invalid('Huffman lengths are not a complete prefix code');
    }
  }

  static ArchiverException _invalid(String reason) =>
      ArchiverException(ArchiverError.invalidFormat, reason);
}
