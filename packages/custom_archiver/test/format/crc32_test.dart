import 'dart:convert';

import 'package:custom_archiver/src/format/crc32.dart';
import 'package:test/test.dart';

void main() {
  test('matches the ISO 3309 / ZIP / PNG check value', () {
    expect(Crc32.of(utf8.encode('123456789')), Crc32.checkValue);
  });

  test('of an empty input is zero', () {
    expect(Crc32.of(const []), 0);
  });

  test('chunked updates match a single pass', () {
    final bytes = utf8.encode('123456789');
    final crc = Crc32()
      ..add(bytes.sublist(0, 4))
      ..add(bytes.sublist(4));
    expect(crc.value, Crc32.checkValue);
  });
}
