import 'package:custom_archiver/src/codec/lz77/lz77_limits.dart';
import 'package:custom_archiver/src/codec/lz77/lz77_token.dart';
import 'package:test/test.dart';

void main() {
  test('limits match the format', () {
    expect(Lz77Limits.minMatchLength, 3);
    expect(Lz77Limits.maxMatchLength, 258);
    expect(Lz77Limits.minOffset, 1);
    expect(Lz77Limits.maxOffset, 32768);
    expect(Lz77Limits.maxBlockLength, 65536);
  });

  test('tokens compare by value', () {
    expect(const Lz77Literal(7), const Lz77Literal(7));
    expect(const Lz77Literal(7), isNot(const Lz77Literal(8)));
    expect(const Lz77Match(3, 1), const Lz77Match(3, 1));
    expect(const Lz77Match(3, 1), isNot(const Lz77Match(3, 2)));
    expect(const Lz77Match(3, 1), isNot(const Lz77Literal(3)));
  });
}
