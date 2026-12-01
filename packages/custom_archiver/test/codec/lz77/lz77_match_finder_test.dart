import 'dart:typed_data';

import 'package:custom_archiver/src/codec/lz77/lz77_limits.dart';
import 'package:custom_archiver/src/codec/lz77/lz77_match_finder.dart';
import 'package:custom_archiver/src/codec/lz77/lz77_token.dart';
import 'package:test/test.dart';

Lz77MatchFinder _finderWithInserted(List<int> data, int upTo) {
  final finder = Lz77MatchFinder(Uint8List.fromList(data));
  for (var i = 0; i < upTo; i++) {
    finder.insert(i);
  }
  return finder;
}

void main() {
  test('finds nothing without earlier positions', () {
    final finder = _finderWithInserted([1, 2, 3, 1, 2, 3], 0);
    expect(finder.findLongest(3), isNull);
  });

  test('finds a repeated sequence', () {
    final finder = _finderWithInserted([1, 2, 3, 1, 2, 3], 3);
    expect(finder.findLongest(3), const Lz77Match(3, 3));
  });

  test('ignores matches shorter than the minimum', () {
    final finder = _finderWithInserted([1, 2, 9, 1, 2, 8], 3);
    expect(finder.findLongest(3), isNull);
  });

  test('does not run past the end of the data', () {
    final finder = _finderWithInserted([5, 5, 5, 5], 1);
    expect(finder.findLongest(1), const Lz77Match(3, 1));
    expect(finder.findLongest(2), isNull);
  });

  test('prefers the longest candidate', () {
    final data = [1, 2, 3, 0, 1, 2, 3, 4, 0, 1, 2, 3, 4];
    final finder = _finderWithInserted(data, 9);
    expect(finder.findLongest(9), const Lz77Match(4, 5));
  });

  test('caps the length at the maximum', () {
    final data = List.filled(1000, 7);
    final finder = _finderWithInserted(data, 1);
    expect(
        finder.findLongest(1), const Lz77Match(Lz77Limits.maxMatchLength, 1));
  });

  test('does not reach beyond the window', () {
    final data = [1, 2, 3, ...List.filled(Lz77Limits.maxOffset, 0), 1, 2, 3];
    final finder = _finderWithInserted(data, data.length - 3);
    expect(finder.findLongest(data.length - 3), isNull);
  });
}
