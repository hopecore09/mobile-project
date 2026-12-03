import 'dart:typed_data';

import 'package:custom_archiver/custom_archiver.dart';
import 'package:custom_archiver/src/codec/bit/bit_reader.dart';
import 'package:custom_archiver/src/codec/bit/bit_writer.dart';
import 'package:custom_archiver/src/codec/huffman/canonical_huffman.dart';
import 'package:custom_archiver/src/codec/huffman/huffman_code_lengths.dart';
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

int _maxLength(List<int> lengths) =>
    lengths.fold(0, (best, length) => length > best ? length : best);

int _kraft(List<int> lengths) {
  var kraft = 0;
  for (final length in lengths) {
    if (length > 0) kraft += 1 << (15 - length);
  }
  return kraft;
}

List<int> _roundTrip(CanonicalHuffman table, List<int> symbols) {
  final writer = BitWriter();
  for (final symbol in symbols) {
    table.encode(writer, symbol);
  }
  final reader = BitReader(writer.takeBytes());
  return [for (final _ in symbols) table.decode(reader)];
}

void main() {
  group('CanonicalHuffman.fromLengths', () {
    test('assigns codes by the format algorithm', () {
      final table = CanonicalHuffman.fromLengths([2, 1, 2]);
      expect(table.lengths, [2, 1, 2]);
      expect(table.codeOf(1), 0);
      expect(table.codeOf(0), 2);
      expect(table.codeOf(2), 3);
    });

    test('round-trips a mix of symbols', () {
      final table = CanonicalHuffman.fromLengths([2, 1, 2]);
      expect(_roundTrip(table, [1, 0, 2, 1]), [1, 0, 2, 1]);
    });

    test('uses the single-symbol exception', () {
      final table = CanonicalHuffman.fromLengths([0, 1, 0]);
      expect(table.codeOf(1), 0);
      expect(_roundTrip(table, [1, 1, 1]), [1, 1, 1]);
    });

    test('allows an empty Dist-style table', () {
      final table = CanonicalHuffman.fromLengths([0, 0, 0], allowEmpty: true);
      expect(table.lengths, [0, 0, 0]);
      expect(() => table.decode(BitReader(Uint8List(0))), _invalidFormat);
    });

    test('rejects an empty table by default', () {
      expect(() => CanonicalHuffman.fromLengths([0, 0]), _invalidFormat);
    });

    test('rejects a single symbol whose length is not 1', () {
      expect(() => CanonicalHuffman.fromLengths([2]), _invalidFormat);
    });

    test('rejects an over-subscribed table', () {
      expect(() => CanonicalHuffman.fromLengths([1, 1, 1]), _invalidFormat);
    });

    test('rejects an incomplete table', () {
      expect(() => CanonicalHuffman.fromLengths([2, 2, 0]), _invalidFormat);
    });

    test('rejects a length above 15', () {
      expect(() => CanonicalHuffman.fromLengths([16, 16]), _invalidFormat);
    });

    test('rejects a truncated bit stream', () {
      final table = CanonicalHuffman.fromLengths(List.filled(8, 3));
      final reader = BitReader(Uint8List.fromList([0x00]));
      expect(table.decode(reader), 0);
      expect(table.decode(reader), 0);
      expect(() => table.decode(reader), _truncated);
    });

    test('rejects a bit sequence that is not a code', () {
      final table = CanonicalHuffman.fromLengths([0, 1, 0]);
      final reader = BitReader(Uint8List.fromList([0x80]));
      expect(() => table.decode(reader), _invalidFormat);
    });
  });

  group('HuffmanCodeLengths.fromFrequencies', () {
    test('leaves an unused alphabet empty', () {
      expect(HuffmanCodeLengths.fromFrequencies([0, 0, 0]), [0, 0, 0]);
    });

    test('gives a single used symbol length 1', () {
      expect(HuffmanCodeLengths.fromFrequencies([0, 7, 0]), [0, 1, 0]);
    });

    test('gives two used symbols length 1', () {
      expect(HuffmanCodeLengths.fromFrequencies([4, 0, 1]), [1, 0, 1]);
    });

    test('is deterministic and forms a complete prefix code', () {
      final frequencies = [8, 0, 4, 2, 2, 1, 1];
      final lengths = HuffmanCodeLengths.fromFrequencies(frequencies);
      expect(HuffmanCodeLengths.fromFrequencies(frequencies), lengths);
      expect(_kraft(lengths), 1 << 15);
      expect(_maxLength(lengths), lessThanOrEqualTo(15));
      expect(CanonicalHuffman.fromLengths(lengths).lengths, lengths);
    });

    test('rejects more symbols than the max code length can distinguish', () {
      expect(
        () => HuffmanCodeLengths.fromFrequencies(
          List.filled(5, 1),
          maxCodeLength: 2,
        ),
        throwsArgumentError,
      );
    });

    test('caps lengths at 15 for a skewed alphabet', () {
      final frequencies = List<int>.filled(24, 0);
      frequencies[0] = 1;
      frequencies[1] = 1;
      for (var i = 2; i < frequencies.length; i++) {
        frequencies[i] = frequencies[i - 1] + frequencies[i - 2];
      }
      final lengths = HuffmanCodeLengths.fromFrequencies(frequencies);
      expect(_maxLength(lengths), 15);
      expect(_kraft(lengths), 1 << 15);
      final table = CanonicalHuffman.fromFrequencies(frequencies);
      final symbols = [for (var i = 0; i < frequencies.length; i++) i];
      expect(_roundTrip(table, symbols), symbols);
    });
  });
}
