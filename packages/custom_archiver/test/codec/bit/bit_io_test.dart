import 'dart:typed_data';

import 'package:custom_archiver/custom_archiver.dart';
import 'package:custom_archiver/src/codec/bit/bit_reader.dart';
import 'package:custom_archiver/src/codec/bit/bit_writer.dart';
import 'package:test/test.dart';

Uint8List _write(void Function(BitWriter writer) body) {
  final writer = BitWriter();
  body(writer);
  return writer.takeBytes();
}

final _truncated = throwsA(
  isA<ArchiverException>().having(
    (e) => e.code,
    'code',
    ArchiverError.truncatedData,
  ),
);

final _invalidFormat = throwsA(
  isA<ArchiverException>().having(
    (e) => e.code,
    'code',
    ArchiverError.invalidFormat,
  ),
);

void main() {
  group('BitWriter', () {
    test('writes nothing as an empty list', () {
      expect(_write((_) {}), isEmpty);
    });

    test('packs bits most-significant bit first', () {
      expect(_write((w) => w.writeBits(0x5, 3)), [0xA0]);
      expect(_write((w) => w.writeBits(0xB1, 8)), [0xB1]);
      expect(
        _write((w) {
          w.writeBits(0x5, 3);
          w.writeBits(0x03, 5);
        }),
        [0xA3],
      );
    });

    test('spans a byte boundary', () {
      expect(
        _write((w) {
          w.writeBits(0x1F, 5);
          w.writeBits(0x155, 9);
        }),
        [0xFD, 0x54],
      );
    });

    test('pads the last byte with zeros', () {
      expect(_write((w) => w.writeBits(1, 1)), [0x80]);
    });

    test('ignores a zero-length write', () {
      expect(
        _write((w) {
          w.writeBits(0, 0);
          w.writeBits(1, 1);
        }),
        [0x80],
      );
    });

    test('rejects a bit count outside 0..32', () {
      expect(() => BitWriter().writeBits(0, -1), throwsArgumentError);
      expect(() => BitWriter().writeBits(0, 33), throwsArgumentError);
    });

    test('rejects a value that does not fit in the bit count', () {
      expect(() => BitWriter().writeBits(-1, 3), throwsArgumentError);
      expect(() => BitWriter().writeBits(8, 3), throwsArgumentError);
      expect(() => BitWriter().writeBits(1, 0), throwsArgumentError);
      expect(_write((w) => w.writeBits(7, 3)), [0xE0]);
    });
  });

  group('BitReader', () {
    test('round-trips values of several widths', () {
      final bytes = _write((w) {
        w.writeBits(1, 1);
        w.writeBits(0, 1);
        w.writeBits(0x5, 3);
        w.writeBits(0x1234, 16);
        w.writeBits(0, 3);
      });
      final reader = BitReader(bytes);
      expect(reader.readBits(1), 1);
      expect(reader.readBits(1), 0);
      expect(reader.readBits(3), 0x5);
      expect(reader.peekBits(16), 0x1234);
      expect(reader.readBits(16), 0x1234);
      expect(reader.readBits(3), 0);
      expect(reader.remainingBitCount, 0);
      expect(reader.checkZeroPadding, returnsNormally);
    });

    test('peekBits does not consume bits', () {
      final reader = BitReader(Uint8List.fromList([0xA0]));
      expect(reader.peekBits(3), 0x5);
      expect(reader.peekBits(3), 0x5);
      expect(reader.readBits(3), 0x5);
    });

    test('throws when the stream is truncated', () {
      final reader = BitReader(Uint8List.fromList([0xFF]));
      expect(() => reader.readBits(9), _truncated);
      expect(reader.readBits(8), 0xFF);
    });

    test('rejects non-zero padding bits', () {
      final reader = BitReader(Uint8List.fromList([0xA8]));
      expect(reader.readBits(3), 0x5);
      expect(reader.checkZeroPadding, _invalidFormat);
    });

    test('rejects leftover bytes after the stream', () {
      final reader = BitReader(Uint8List.fromList([0xA0, 0x00]));
      expect(reader.readBits(3), 0x5);
      expect(reader.checkZeroPadding, _invalidFormat);
    });

    test('accepts zero padding in the last byte', () {
      final reader = BitReader(Uint8List.fromList([0xA0]));
      expect(reader.readBits(3), 0x5);
      expect(reader.checkZeroPadding, returnsNormally);
    });

    test('rejects a preloaded zero extra byte after short padding', () {
      final reader = BitReader(Uint8List.fromList([0x80, 0x00]));
      expect(reader.lookBits(9), 0x100);
      expect(reader.readBits(2), 2);
      expect(reader.checkZeroPadding, _invalidFormat);
    });

    test('skipBits advances the cursor', () {
      final reader = BitReader(Uint8List.fromList([0xF0]));
      reader.skipBits(4);
      expect(reader.readBits(4), 0);
    });
  });
}
