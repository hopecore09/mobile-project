import 'dart:typed_data';

import '../../api/archiver_error.dart';
import '../../api/archiver_exception.dart';
import 'canonical_huffman.dart';
import 'huffman_alphabets.dart';
import 'huffman_code_lengths.dart';

class HuffmanTableCodec {
  static int encodedSize(int symbolCount) => 2 + (symbolCount + 1) ~/ 2;

  static Uint8List encodeLitLen(List<int> lengths) {
    _checkCount(lengths, LitLenAlphabet.size);
    if (lengths[LitLenAlphabet.endOfBlock] == 0) {
      throw const ArchiverException(
        ArchiverError.invalidFormat,
        'LitLen table is missing the end-of-block symbol',
      );
    }
    CanonicalHuffman.fromLengths(lengths);
    return encode(lengths);
  }

  static Uint8List encodeDist(List<int> lengths) {
    _checkCount(lengths, DistAlphabet.size);
    CanonicalHuffman.fromLengths(lengths, allowEmpty: true);
    return encode(lengths);
  }

  static void _checkCount(List<int> lengths, int symbolCount) {
    if (lengths.length != symbolCount) {
      throw ArchiverException(
        ArchiverError.invalidFormat,
        'Huffman table has ${lengths.length} symbols, expected $symbolCount',
      );
    }
  }

  static Uint8List encode(List<int> lengths) {
    if (lengths.length > 0xFFFF) {
      throw ArgumentError.value(
        lengths.length,
        'lengths',
        'must not exceed 65535 symbols',
      );
    }
    for (var i = 0; i < lengths.length; i++) {
      final length = lengths[i];
      if (length < 0 || length > HuffmanCodeLengths.maxLength) {
        throw ArgumentError.value(
          length,
          'lengths[$i]',
          'must be in 0..${HuffmanCodeLengths.maxLength}',
        );
      }
    }
    final bytes = Uint8List(encodedSize(lengths.length));
    bytes[0] = lengths.length & 0xFF;
    bytes[1] = lengths.length >> 8;
    for (var i = 0; i < lengths.length; i += 2) {
      final high = lengths[i];
      final low = i + 1 < lengths.length ? lengths[i + 1] : 0;
      bytes[2 + i ~/ 2] = (high << 4) | low;
    }
    return bytes;
  }

  static ({CanonicalHuffman table, int bytesRead}) decodeLitLen(
    Uint8List data, {
    int offset = 0,
  }) =>
      _decode(
        data,
        offset: offset,
        symbolCount: LitLenAlphabet.size,
        requiredSymbol: LitLenAlphabet.endOfBlock,
      );

  static ({CanonicalHuffman table, int bytesRead}) decodeDist(
    Uint8List data, {
    int offset = 0,
  }) =>
      _decode(
        data,
        offset: offset,
        symbolCount: DistAlphabet.size,
        allowEmpty: true,
      );

  static ({CanonicalHuffman table, int bytesRead}) _decode(
    Uint8List data, {
    required int offset,
    required int symbolCount,
    bool allowEmpty = false,
    int? requiredSymbol,
  }) {
    if (offset + 2 > data.length) {
      throw const ArchiverException(
        ArchiverError.truncatedData,
        'Huffman table ended before the symbol count',
      );
    }
    final count = data[offset] | (data[offset + 1] << 8);
    if (count != symbolCount) {
      throw ArchiverException(
        ArchiverError.invalidFormat,
        'Huffman table has $count symbols, expected $symbolCount',
      );
    }
    final size = encodedSize(symbolCount);
    if (offset + size > data.length) {
      throw const ArchiverException(
        ArchiverError.truncatedData,
        'Huffman table ended before all code lengths were read',
      );
    }
    final lengths = List<int>.filled(symbolCount, 0);
    for (var i = 0; i < symbolCount; i += 2) {
      final byte = data[offset + 2 + i ~/ 2];
      lengths[i] = byte >> 4;
      if (i + 1 < symbolCount) {
        lengths[i + 1] = byte & 0x0F;
      } else if (byte & 0x0F != 0) {
        throw const ArchiverException(
          ArchiverError.invalidFormat,
          'Non-zero padding nibble in Huffman code-length table',
        );
      }
    }
    if (requiredSymbol != null && lengths[requiredSymbol] == 0) {
      throw const ArchiverException(
        ArchiverError.invalidFormat,
        'LitLen table is missing the end-of-block symbol',
      );
    }
    return (
      table: CanonicalHuffman.fromLengths(lengths, allowEmpty: allowEmpty),
      bytesRead: size,
    );
  }
}
