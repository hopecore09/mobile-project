import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:custom_archiver/custom_archiver.dart';
import 'package:custom_archiver/src/codec/block/block_decoder.dart';
import 'package:custom_archiver/src/codec/block/block_encoder.dart';
import 'package:custom_archiver/src/codec/huffman/huffman_alphabets.dart';
import 'package:custom_archiver/src/format/crc32.dart';
import 'package:custom_archiver/src/codec/huffman/huffman_table_codec.dart';
import 'package:custom_archiver/src/codec/huffman/canonical_huffman.dart';
import 'package:custom_archiver/src/codec/bit/bit_writer.dart';
import 'package:custom_archiver/src/codec/block/block_frame.dart';
import 'package:custom_archiver/src/codec/block/block_method.dart';
import 'package:custom_archiver/src/codec/lz77/lz77_limits.dart';
import 'package:custom_archiver/src/format/block_limits.dart';
import 'package:test/test.dart';

const _encoder = BlockEncoder(maxBlockLength: BlockLimits.maxBlockLength);
const _decoder = BlockDecoder(maxBlockLength: BlockLimits.maxBlockLength);

final _invalidFormat = throwsA(
  isA<ArchiverException>().having(
    (e) => e.code,
    'code',
    ArchiverError.invalidFormat,
  ),
);

final _crcMismatch = throwsA(
  isA<ArchiverException>().having(
    (e) => e.code,
    'code',
    ArchiverError.crcMismatch,
  ),
);

final _sizeMismatch = throwsA(
  isA<ArchiverException>().having(
    (e) => e.code,
    'code',
    ArchiverError.sizeMismatch,
  ),
);

Uint8List _bytes(List<int> values) => Uint8List.fromList(values);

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

DecodedBlock _roundTrip(Uint8List original) {
  final encoded = _encoder.encode(original);
  final decoded = _decoder.decode(encoded);
  expect(decoded.bytes, original);
  expect(decoded.bytesRead, encoded.length);
  return decoded;
}

const _runLength = 1 + 2 * Lz77Limits.maxMatchLength;

Uint8List _compressedRunBlock(int byte, {bool withEndOfBlock = true}) {
  final lengths = List<int>.filled(LitLenAlphabet.size, 0);
  final matchSymbol = LitLenAlphabet.symbolForLength(Lz77Limits.maxMatchLength);
  lengths[byte] = 1;
  lengths[LitLenAlphabet.endOfBlock] = 2;
  lengths[matchSymbol] = 2;
  final litLen = CanonicalHuffman.fromLengths(lengths);
  final distLengths = List<int>.filled(DistAlphabet.size, 0);
  distLengths[0] = 1;
  final dist = CanonicalHuffman.fromLengths(distLengths);
  final bits = BitWriter()..writeBits(litLen.codeOf(byte), 1);
  for (var i = 0; i < 2; i++) {
    bits
      ..writeBits(litLen.codeOf(matchSymbol), 2)
      ..writeBits(dist.codeOf(0), 1);
  }
  if (withEndOfBlock) {
    bits.writeBits(litLen.codeOf(LitLenAlphabet.endOfBlock), 2);
  } else {
    bits.writeBits(litLen.codeOf(byte), 1);
  }
  final length = withEndOfBlock ? _runLength : _runLength + 1;
  final payload = BytesBuilder(copy: false)
    ..add(HuffmanTableCodec.encodeLitLen(lengths))
    ..add(HuffmanTableCodec.encodeDist(distLengths))
    ..add(bits.takeBytes());
  return BlockFrame.write(
    originalLength: length,
    method: BlockMethod.compressed,
    crc: Crc32.of(List<int>.filled(length, byte)),
    payload: payload.takeBytes(),
  );
}

Uint8List _matchWithoutDistTableBlock() {
  final matchSymbol = LitLenAlphabet.symbolForLength(3);
  final lengths = List<int>.filled(LitLenAlphabet.size, 0);
  lengths[65] = 1;
  lengths[matchSymbol] = 2;
  lengths[LitLenAlphabet.endOfBlock] = 2;
  final litLen = CanonicalHuffman.fromLengths(lengths);
  final bits = BitWriter()
    ..writeBits(litLen.codeOf(65), 1)
    ..writeBits(litLen.codeOf(matchSymbol), 2)
    ..writeBits(litLen.codeOf(LitLenAlphabet.endOfBlock), 2);
  final payload = BytesBuilder(copy: false)
    ..add(HuffmanTableCodec.encodeLitLen(lengths))
    ..add(HuffmanTableCodec.encodeDist(List.filled(DistAlphabet.size, 0)))
    ..add(bits.takeBytes());
  return BlockFrame.write(
    originalLength: 400,
    method: BlockMethod.compressed,
    crc: 0,
    payload: payload.takeBytes(),
  );
}

void main() {
  group('BlockEncoder and BlockDecoder', () {
    test('rejects a length symbol when the Dist table is empty', () {
      final encoded = _matchWithoutDistTableBlock();
      final frame = BlockFrame.read(encoded);
      expect(frame.storedLength, lessThanOrEqualTo(frame.originalLength));
      expect(() => _decoder.decode(encoded), _invalidFormat);
    });

    test('rejects an empty data block', () {
      expect(() => _encoder.encode(Uint8List(0)), throwsArgumentError);
    });

    test('round-trips a single byte as a stored block', () {
      final decoded = _roundTrip(_bytes([0]));
      expect(decoded.method, BlockMethod.stored);
    });

    test('round-trips a tiny mix of literals including zero', () {
      _roundTrip(_bytes([0, 1, 2, 0, 255]));
    });

    test('stores incompressible random data uncompressed', () {
      final original = _random(1024, 1);
      final decoded = _roundTrip(original);
      expect(decoded.method, BlockMethod.stored);
    });

    test('compresses repeated text', () {
      final original = _text(4096);
      final decoded = _roundTrip(original);
      expect(decoded.method, BlockMethod.compressed);
    });

    test('round-trips exactly 64 KiB of text', () {
      final decoded = _roundTrip(_text(BlockLimits.maxBlockLength));
      expect(decoded.method, BlockMethod.compressed);
    });

    test('round-trips a match at the maximum length and offset', () {
      final prefix = _random(Lz77Limits.maxOffset, 3);
      final original = Uint8List.fromList([
        ...prefix,
        ...prefix.sublist(0, 1024),
      ]);
      final decoded = _roundTrip(original);
      expect(decoded.method, BlockMethod.compressed);
    });

    test('does not treat a literal as a negative match length', () {
      expect(() => LitLenAlphabet.lengthOf(0), throwsArgumentError);
      expect(() => LitLenAlphabet.lengthOf(256), throwsArgumentError);
      _roundTrip(_bytes([0, 0, 0, 1, 2, 3]));
    });

    test('rejects a corrupted CRC', () {
      final encoded = _encoder.encode(_text(256));
      encoded[BlockFrame.headerSize - 1] ^= 0xFF;
      expect(() => _decoder.decode(encoded), _crcMismatch);
    });

    test('rejects an unknown method', () {
      final encoded = _encoder.encode(_bytes([1, 2, 3, 4]));
      encoded[BlockFrame.methodOffset] = 2;
      expect(() => _decoder.decode(encoded), _invalidFormat);
    });

    test('rejects a decoded length shorter than originalLength', () {
      final encoded = _encoder.encode(_text(4096));
      expect(BlockFrame.read(encoded).method, BlockMethod.compressed);
      ByteData.sublistView(encoded).setUint32(
        BlockFrame.originalLengthOffset,
        5000,
        Endian.little,
      );
      expect(() => _decoder.decode(encoded), _sizeMismatch);
    });

    test('rejects a decoded length longer than originalLength', () {
      final encoded = _encoder.encode(_text(4096));
      expect(BlockFrame.read(encoded).method, BlockMethod.compressed);
      ByteData.sublistView(encoded).setUint32(
        BlockFrame.originalLengthOffset,
        BlockFrame.read(encoded).storedLength,
        Endian.little,
      );
      expect(() => _decoder.decode(encoded), _invalidFormat);
    });

    test('rejects a compressed block larger than its original data', () {
      final encoded = _encoder.encode(_text(4096));
      final frame = BlockFrame.read(encoded);
      expect(frame.method, BlockMethod.compressed);
      ByteData.sublistView(encoded).setUint32(
        BlockFrame.originalLengthOffset,
        frame.storedLength - 1,
        Endian.little,
      );
      expect(() => _decoder.decode(encoded), _invalidFormat);
    });

    test('decode returns a copy of a stored block', () {
      final original = _random(32, 8);
      final encoded = _encoder.encode(original);
      expect(BlockFrame.read(encoded).method, BlockMethod.stored);
      final decoded = _decoder.decode(encoded);
      expect(decoded.bytes, original);
      encoded[BlockFrame.headerSize] ^= 0xFF;
      expect(decoded.bytes, original);
    });

    test('decodePayload of a stored block aliases the payload', () {
      final encoded = _encoder.encode(_random(32, 8));
      final frame = BlockFrame.read(encoded);
      expect(frame.method, BlockMethod.stored);
      final decoded = _decoder.decodePayload(frame, frame.payload);
      expect(decoded, same(frame.payload));
      frame.payload[0] ^= 0xFF;
      expect(decoded[0], frame.payload[0]);
    });

    test('decodes a header and payload given separately', () {
      final original = _text(4096);
      final encoded = _encoder.encode(original);
      final frame = BlockFrame.read(encoded);
      final header = BlockFrame.readHeader(encoded);
      expect(_decoder.decodePayload(header, frame.payload), original);
    });

    test('rejects a payload whose size differs from storedLength', () {
      final encoded = _encoder.encode(_text(4096));
      final frame = BlockFrame.read(encoded);
      final header = BlockFrame.readHeader(encoded);
      final shorter = Uint8List.sublistView(frame.payload, 1);
      expect(() => _decoder.decodePayload(header, shorter), _invalidFormat);
    });

    test('validates the header given to decodePayload', () {
      final encoded = _encoder.encode(_random(32, 8));
      final frame = BlockFrame.read(encoded);
      const header = BlockHeader(
        originalLength: 31,
        storedLength: 32,
        method: BlockMethod.stored,
        crc: 0,
      );
      expect(
          () => _decoder.decodePayload(header, frame.payload), _invalidFormat);
    });

    test('rejects a huge storedLength before looking at the payload', () {
      final encoded = _encoder.encode(_text(4096));
      ByteData.sublistView(encoded).setUint32(
        BlockFrame.storedLengthOffset,
        0xFFFFFFFF,
        Endian.little,
      );
      expect(() => _decoder.decode(encoded), _invalidFormat);
    });

    test('rejects an extra byte after the Huffman bit stream', () {
      final encoded = _compressedRunBlock(65);
      final frame = BlockFrame.read(encoded);
      expect(frame.method, BlockMethod.compressed);
      final padded = Uint8List(encoded.length + 1)
        ..setRange(0, encoded.length, encoded);
      ByteData.sublistView(padded).setUint32(
        BlockFrame.storedLengthOffset,
        frame.storedLength + 1,
        Endian.little,
      );
      expect(() => _decoder.decode(padded), _invalidFormat);
    });

    test('maps a bit stream that ends before EOB to invalidFormat', () {
      final encoded = _compressedRunBlock(65, withEndOfBlock: false);
      expect(
        () => _decoder.decode(encoded),
        throwsA(
          isA<ArchiverException>()
              .having((e) => e.code, 'code', ArchiverError.invalidFormat)
              .having(
                (e) => (e.cause as ArchiverException).code,
                'cause code',
                ArchiverError.truncatedData,
              ),
        ),
      );
    });

    test('maps Huffman tables cut off inside storedLength to invalidFormat',
        () {
      final encoded = BlockFrame.write(
        originalLength: 100,
        method: BlockMethod.compressed,
        crc: 0,
        payload: [1, 2, 3],
      );
      expect(() => _decoder.decode(encoded), _invalidFormat);
    });

    test('still reports a frame shorter than storedLength as truncated', () {
      final encoded = _encoder.encode(_text(4096));
      final cut = Uint8List.sublistView(encoded, 0, encoded.length - 1);
      expect(
        () => _decoder.decode(cut),
        throwsA(
          isA<ArchiverException>()
              .having((e) => e.code, 'code', ArchiverError.truncatedData),
        ),
      );
    });

    test('rejects a non-zero padding tail after EOB', () {
      final encoded = _compressedRunBlock(65);
      expect(_decoder.decode(encoded).bytes, List<int>.filled(_runLength, 65));
      encoded[encoded.length - 1] |= 0x01;
      expect(() => _decoder.decode(encoded), _invalidFormat);
    });

    test('rejects a stored block whose lengths disagree', () {
      final encoded = _encoder.encode(_random(32, 8));
      expect(BlockFrame.read(encoded).method, BlockMethod.stored);
      ByteData.sublistView(encoded).setUint32(
        BlockFrame.originalLengthOffset,
        31,
        Endian.little,
      );
      expect(() => _decoder.decode(encoded), _invalidFormat);
    });
  });
}
