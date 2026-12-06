import 'dart:typed_data';

import 'package:custom_archiver/src/archive/archive_layout.dart';
import 'package:test/test.dart';

void main() {
  group('ArchiveLayout integers', () {
    test('writes little-endian bytes', () {
      expect(ArchiveLayout.uint16(0x0102), [0x02, 0x01]);
      expect(ArchiveLayout.uint32(0x01020304), [0x04, 0x03, 0x02, 0x01]);
      expect(
        ArchiveLayout.uint64(0x0102030405060708),
        [0x08, 0x07, 0x06, 0x05, 0x04, 0x03, 0x02, 0x01],
      );
    });

    test('reads little-endian bytes at an offset', () {
      final bytes = Uint8List.fromList([
        0xAA,
        0x02,
        0x01,
        0x04,
        0x03,
        0x02,
        0x01,
        0x08,
        0x07,
        0x06,
        0x05,
        0x04,
        0x03,
        0x02,
        0x01,
      ]);
      expect(ArchiveLayout.readUint16(bytes, 1), 0x0102);
      expect(ArchiveLayout.readUint32(bytes, 3), 0x01020304);
      expect(ArchiveLayout.readUint64(bytes, 7), 0x0102030405060708);
    });

    test('round-trips boundary values', () {
      for (final value in [0, 1, 0xFF, 0x100, 0xFFFF]) {
        expect(ArchiveLayout.readUint16(ArchiveLayout.uint16(value), 0), value);
      }
      for (final value in [0, 1, 0xFFFF, 0x10000, 0x7FFFFFFF, 0xFFFFFFFF]) {
        expect(ArchiveLayout.readUint32(ArchiveLayout.uint32(value), 0), value);
      }
      for (final value in [0, 1, 0xFFFFFFFF, 0x100000000, 0x7FFFFFFFFFFFFFFF]) {
        expect(ArchiveLayout.readUint64(ArchiveLayout.uint64(value), 0), value);
      }
    });

    test('reads the top byte of a uint32 as unsigned', () {
      expect(ArchiveLayout.readUint32([0xFF, 0xFF, 0xFF, 0xFF], 0), 0xFFFFFFFF);
    });
  });
}
