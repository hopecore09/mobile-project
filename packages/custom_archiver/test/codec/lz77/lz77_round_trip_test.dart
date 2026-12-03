import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:custom_archiver/src/codec/lz77/lz77_block_writer.dart';
import 'package:custom_archiver/src/codec/lz77/lz77_encoder.dart';
import 'package:custom_archiver/src/codec/lz77/lz77_limits.dart';
import 'package:custom_archiver/src/codec/lz77/lz77_token.dart';
import 'package:custom_archiver/src/format/block_limits.dart';
import 'package:test/test.dart';

const _encoder = Lz77Encoder(maxBlockLength: BlockLimits.maxBlockLength);
Uint8List _random(int length, int seed) {
  final random = Random(seed);
  return Uint8List.fromList(
    List<int>.generate(length, (_) => random.nextInt(256)),
  );
}

Uint8List _text(int length) {
  const sentence = 'Архиватор сжимает файлы по блокам, the quick brown fox '
      'jumps over the lazy dog. ';
  final buffer = StringBuffer();
  while (buffer.length < length) {
    buffer.write(sentence);
  }
  return Uint8List.fromList(utf8.encode(buffer.toString()).sublist(0, length));
}

Uint8List _decodeTokens(Iterable<Lz77Token> tokens) {
  final writer = Lz77BlockWriter(maxBlockLength: BlockLimits.maxBlockLength);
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

List<Lz77Token> _roundTrip(Uint8List data) {
  final tokens = _encoder.encode(data);
  for (final token in tokens) {
    if (token is Lz77Match) {
      expect(token.length, inInclusiveRange(3, 258));
      expect(token.offset, inInclusiveRange(1, 32768));
    }
  }
  expect(_decodeTokens(tokens), data);
  return tokens;
}

Iterable<Lz77Match> _matches(List<Lz77Token> tokens) =>
    tokens.whereType<Lz77Match>();

void main() {
  test('empty block', () {
    expect(_roundTrip(Uint8List(0)), isEmpty);
  });

  test('one byte', () {
    expect(_roundTrip(Uint8List.fromList([42])), [const Lz77Literal(42)]);
  });

  test('all-same bytes use maximal overlapping matches', () {
    final tokens = _roundTrip(Uint8List(BlockLimits.maxBlockLength));
    expect(tokens.first, const Lz77Literal(0));
    expect(
      _matches(tokens).take(10),
      everyElement(const Lz77Match(Lz77Limits.maxMatchLength, 1)),
    );
    expect(tokens.length, lessThan(300));
  });

  test('random bytes', () {
    _roundTrip(_random(10000, 1));
  });

  test('text compresses', () {
    final data = _text(20000);
    final tokens = _roundTrip(data);
    expect(tokens.length, lessThan(data.length ~/ 10));
  });

  test('exactly 64 KiB of random bytes', () {
    _roundTrip(_random(BlockLimits.maxBlockLength, 2));
  });

  test('exactly 64 KiB of text', () {
    _roundTrip(_text(BlockLimits.maxBlockLength));
  });

  test('a match at the maximum length and offset', () {
    final prefix = _random(Lz77Limits.maxOffset, 3);
    final data = Uint8List.fromList([
      ...prefix,
      ...prefix.sublist(0, Lz77Limits.maxMatchLength),
    ]);
    final tokens = _roundTrip(data);
    expect(
      tokens.last,
      const Lz77Match(Lz77Limits.maxMatchLength, Lz77Limits.maxOffset),
    );
  });

  test('a repeat just beyond the window is not referenced', () {
    final prefix = _random(Lz77Limits.maxOffset + 1, 4);
    final data = Uint8List.fromList([
      ...prefix,
      ...prefix.sublist(0, Lz77Limits.maxMatchLength),
    ]);
    final tokens = _roundTrip(data);
    expect(
      _matches(tokens).where((m) => m.offset > Lz77Limits.maxOffset),
      isEmpty,
    );
    expect(
      _matches(tokens).where((m) => m.length == Lz77Limits.maxMatchLength),
      isEmpty,
    );
  });

  test('overlapping matches with offset smaller than length', () {
    final data = Uint8List.fromList(
      List<int>.generate(1000, (i) => 'abc'.codeUnitAt(i % 3)),
    );
    final tokens = _roundTrip(data);
    expect(_matches(tokens).where((m) => m.offset < m.length), isNotEmpty);
  });

  test('defers a short match to a longer one starting one byte later', () {
    final data = Uint8List.fromList('ABCxBCDEFABCDEF'.codeUnits);
    expect(_encoder.encode(data), [
      for (final byte in 'ABCxBCDEF'.codeUnits) Lz77Literal(byte),
      const Lz77Literal(65),
      const Lz77Match(5, 6),
    ]);
    expect(_decodeTokens(_encoder.encode(data)), data);
  });

  test('encoding is deterministic', () {
    final data = _text(5000);
    expect(_encoder.encode(data), _encoder.encode(data));
  });

  test('rejects a block larger than 64 KiB', () {
    expect(
      () => _encoder.encode(Uint8List(BlockLimits.maxBlockLength + 1)),
      throwsArgumentError,
    );
  });
}
