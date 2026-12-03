import 'dart:typed_data';

import 'package:custom_archiver/custom_archiver.dart';
import 'package:custom_archiver/src/codec/huffman/canonical_huffman.dart';
import 'package:custom_archiver/src/codec/huffman/huffman_alphabets.dart';
import 'package:custom_archiver/src/codec/lz77/lz77_limits.dart';
import 'package:custom_archiver/src/codec/huffman/huffman_table_codec.dart';
import 'package:test/test.dart';

final _invalidFormat = throwsA(
  isA<ArchiverException>().having(
    (e) => e.code,
    'code',
    ArchiverError.invalidFormat,
  ),
);

final _truncated = throwsA(
  isA<ArchiverException>().having(
    (e) => e.code,
    'code',
    ArchiverError.truncatedData,
  ),
);

List<int> _litLenOnlyEob() {
  final lengths = List<int>.filled(LitLenAlphabet.size, 0);
  lengths[LitLenAlphabet.endOfBlock] = 1;
  return lengths;
}

void main() {
  group('DistAlphabet', () {
    test('covers the full offset range with the documented extra bits', () {
      final expectedExtra = [
        0,
        0,
        1,
        2,
        3,
        4,
        5,
        6,
        7,
        8,
        9,
        10,
        11,
        12,
        13,
        14
      ];
      final expectedBase = [
        1,
        2,
        3,
        5,
        9,
        17,
        33,
        65,
        129,
        257,
        513,
        1025,
        2049,
        4097,
        8193,
        16385,
      ];
      for (var code = 0; code < DistAlphabet.size; code++) {
        expect(DistAlphabet.extraBitCount(code), expectedExtra[code]);
        expect(DistAlphabet.baseOffset(code), expectedBase[code]);
        final last = expectedBase[code] + (1 << expectedExtra[code]) - 1;
        expect(DistAlphabet.decodeOffset(code, 0), expectedBase[code]);
        expect(
          DistAlphabet.decodeOffset(code, (1 << expectedExtra[code]) - 1),
          last,
        );
        expect(DistAlphabet.encodeOffset(expectedBase[code]), (code, 0));
        expect(
          DistAlphabet.encodeOffset(last),
          (code, (1 << expectedExtra[code]) - 1),
        );
      }
      expect(DistAlphabet.encodeOffset(32768), (15, 16383));
    });
  });

  group('LitLenAlphabet and DistAlphabet limits', () {
    test('match the LZ77 limits', () {
      expect(LitLenAlphabet.minMatchLength, Lz77Limits.minMatchLength);
      expect(LitLenAlphabet.maxMatchLength, Lz77Limits.maxMatchLength);
      expect(DistAlphabet.minOffset, Lz77Limits.minOffset);
      expect(DistAlphabet.maxOffset, Lz77Limits.maxOffset);
    });

    test('lengthOf rejects a literal or EOB symbol', () {
      expect(() => LitLenAlphabet.lengthOf(255), throwsArgumentError);
      expect(() => LitLenAlphabet.lengthOf(256), throwsArgumentError);
      expect(() => LitLenAlphabet.lengthOf(513), throwsArgumentError);
      expect(LitLenAlphabet.lengthOf(257), 3);
      expect(LitLenAlphabet.lengthOf(512), 258);
    });
  });

  group('HuffmanTableCodec', () {
    test('round-trips a Dist table, including an empty one', () {
      final empty =
          HuffmanTableCodec.encodeDist(List.filled(DistAlphabet.size, 0));
      expect(empty.sublist(0, 2), [16, 0]);
      expect(empty.length, HuffmanTableCodec.encodedSize(DistAlphabet.size));
      final decoded = HuffmanTableCodec.decodeDist(empty);
      expect(decoded.bytesRead, empty.length);
      expect(decoded.table.lengths, List.filled(DistAlphabet.size, 0));

      final lengths = CanonicalHuffman.fromFrequencies([
        0,
        8,
        0,
        4,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        1,
        0,
        0,
        2,
      ]).lengths;
      final bytes = HuffmanTableCodec.encodeDist(lengths);
      expect(HuffmanTableCodec.decodeDist(bytes).table.lengths, lengths);
    });

    test('round-trips a LitLen table that uses only EOB', () {
      final lengths = _litLenOnlyEob();
      final bytes = HuffmanTableCodec.encodeLitLen(lengths);
      expect(bytes.length, 259);
      expect(bytes.sublist(0, 2), [0x01, 0x02]);
      expect(bytes.last & 0x0F, 0);
      final decoded = HuffmanTableCodec.decodeLitLen(bytes);
      expect(decoded.bytesRead, 259);
      expect(decoded.table.lengths, lengths);
      expect(decoded.table.codeOf(LitLenAlphabet.endOfBlock), 0);
    });

    test('rejects a non-zero padding nibble when N is 513', () {
      final bytes = HuffmanTableCodec.encodeLitLen(_litLenOnlyEob());
      bytes[bytes.length - 1] = (bytes.last & 0xF0) | 0x01;
      expect(() => HuffmanTableCodec.decodeLitLen(bytes), _invalidFormat);
    });

    test('rejects a wrong symbol count', () {
      final bytes = HuffmanTableCodec.encodeLitLen(_litLenOnlyEob());
      bytes[0] = 0x00;
      bytes[1] = 0x02;
      expect(() => HuffmanTableCodec.decodeLitLen(bytes), _invalidFormat);
    });

    test('rejects a LitLen table without an end-of-block symbol', () {
      final lengths = List<int>.filled(LitLenAlphabet.size, 0);
      lengths[0] = 1;
      expect(
        () => HuffmanTableCodec.encodeLitLen(lengths),
        _invalidFormat,
      );
    });

    test('rejects encoding a LitLen table of the wrong size', () {
      expect(
        () => HuffmanTableCodec.encodeLitLen(List.filled(16, 0)),
        _invalidFormat,
      );
    });

    test('rejects encoding a Dist table of the wrong size', () {
      expect(
        () => HuffmanTableCodec.encodeDist(_litLenOnlyEob()),
        _invalidFormat,
      );
    });

    test('rejects a truncated table', () {
      final bytes = HuffmanTableCodec.encodeLitLen(_litLenOnlyEob());
      expect(
        () => HuffmanTableCodec.decodeLitLen(
          Uint8List.sublistView(bytes, 0, 10),
        ),
        _truncated,
      );
    });
  });
}
