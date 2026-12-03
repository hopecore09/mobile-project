import 'dart:typed_data';

import 'package:custom_archiver/custom_archiver.dart';
import 'package:custom_archiver/src/codec/lz77/lz77_block_writer.dart';
import 'package:custom_archiver/src/codec/lz77/lz77_limits.dart';
import 'package:custom_archiver/src/codec/lz77/lz77_token.dart';
import 'package:custom_archiver/src/format/block_limits.dart';
import 'package:test/test.dart';

final _invalidFormat = throwsA(
  isA<ArchiverException>().having(
    (e) => e.code,
    'code',
    ArchiverError.invalidFormat,
  ),
);

List<Lz77Token> _literals(Iterable<int> bytes) =>
    [for (final byte in bytes) Lz77Literal(byte)];

Uint8List _decode(
  Iterable<Lz77Token> tokens, {
  int maxBlockLength = BlockLimits.maxBlockLength,
}) {
  final writer = Lz77BlockWriter(maxBlockLength: maxBlockLength);
  for (final token in tokens) {
    switch (token) {
      case Lz77Literal(:final byte):
        writer.writeLiteral(byte);
      case Lz77Match(:final length, :final offset):
        writer.copyMatch(length, offset);
    }
  }
  return writer.takeBytes();
}

void main() {
  test('decodes no tokens to an empty block', () {
    expect(_decode(const []), isEmpty);
  });

  test('decodes literals and a back reference', () {
    final tokens = [
      ..._literals([1, 2, 3]),
      const Lz77Match(3, 3)
    ];
    expect(_decode(tokens), [1, 2, 3, 1, 2, 3]);
  });

  test('decodes an overlapping match byte by byte', () {
    final tokens = [
      ..._literals([7, 8]),
      const Lz77Match(5, 2)
    ];
    expect(_decode(tokens), [7, 8, 7, 8, 7, 8, 7]);
  });

  test('decodes a match at the maximum offset and length', () {
    final prefix = List<int>.generate(Lz77Limits.maxOffset, (i) => i % 251);
    final tokens = [
      ..._literals(prefix),
      const Lz77Match(Lz77Limits.maxMatchLength, Lz77Limits.maxOffset),
    ];
    final decoded = _decode(tokens);
    expect(decoded.length, Lz77Limits.maxOffset + Lz77Limits.maxMatchLength);
    expect(
      decoded.sublist(Lz77Limits.maxOffset),
      prefix.sublist(0, Lz77Limits.maxMatchLength),
    );
  });

  test('honours a smaller block length limit', () {
    expect(_decode(_literals([1, 2, 3, 4]), maxBlockLength: 4), [1, 2, 3, 4]);
    expect(
      () => _decode(
        [
          ..._literals([1, 2, 3, 4]),
          const Lz77Literal(5)
        ],
        maxBlockLength: 4,
      ),
      _invalidFormat,
    );
  });

  group('rejects', () {
    final cases = <String, List<Lz77Token>>{
      'offset beyond decoded bytes': [
        ..._literals([1, 2]),
        const Lz77Match(3, 3),
      ],
      'match at the start of a block': [const Lz77Match(3, 1)],
      'zero offset': [
        ..._literals([1]),
        const Lz77Match(3, 0),
      ],
      'offset above the window': [
        ..._literals(List.filled(Lz77Limits.maxOffset + 1, 0)),
        const Lz77Match(3, Lz77Limits.maxOffset + 1),
      ],
      'length below the minimum': [
        ..._literals([1, 2]),
        const Lz77Match(2, 1),
      ],
      'length above the maximum': [
        ..._literals([1]),
        const Lz77Match(Lz77Limits.maxMatchLength + 1, 1),
      ],
      'literal outside a byte': [const Lz77Literal(256)],
      'negative literal': [const Lz77Literal(-1)],
      'output larger than a block': [
        ..._literals([0]),
        for (var i = 0; i < 255; i++)
          const Lz77Match(Lz77Limits.maxMatchLength, 1),
      ],
    };
    cases.forEach((name, tokens) {
      test(name, () => expect(() => _decode(tokens), _invalidFormat));
    });
  });
}
