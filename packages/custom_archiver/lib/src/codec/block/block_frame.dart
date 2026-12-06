import 'dart:typed_data';

import '../../api/archiver_error.dart';
import '../../api/archiver_exception.dart';
import 'block_method.dart';

class BlockHeader {
  final int originalLength;
  final int storedLength;
  final BlockMethod method;
  final int crc;

  const BlockHeader({
    required this.originalLength,
    required this.storedLength,
    required this.method,
    required this.crc,
  });

  void validate(int maxBlockLength) {
    if (originalLength < 1 || originalLength > maxBlockLength) {
      throw ArchiverException(
        ArchiverError.invalidFormat,
        'Block originalLength $originalLength is out of range',
      );
    }
    switch (method) {
      case BlockMethod.stored:
        if (storedLength != originalLength) {
          throw const ArchiverException(
            ArchiverError.invalidFormat,
            'Stored block length does not match originalLength',
          );
        }
      case BlockMethod.compressed:
        if (storedLength > originalLength) {
          throw const ArchiverException(
            ArchiverError.invalidFormat,
            'Compressed block is larger than its original data',
          );
        }
    }
  }
}

class ParsedBlock extends BlockHeader {
  final Uint8List payload;
  final int bytesRead;

  const ParsedBlock({
    required super.originalLength,
    required super.storedLength,
    required super.method,
    required super.crc,
    required this.payload,
    required this.bytesRead,
  });
}

abstract final class BlockFrame {
  static const int originalLengthOffset = 0;
  static const int storedLengthOffset = 4;
  static const int methodOffset = 8;
  static const int crcOffset = 9;
  static const int headerSize = 13;

  static Uint8List write({
    required int originalLength,
    required BlockMethod method,
    required int crc,
    required List<int> payload,
  }) {
    final bytes = Uint8List(headerSize + payload.length);
    final data = ByteData.sublistView(bytes);
    data.setUint32(originalLengthOffset, originalLength, Endian.little);
    data.setUint32(storedLengthOffset, payload.length, Endian.little);
    bytes[methodOffset] = method.code;
    data.setUint32(crcOffset, crc, Endian.little);
    bytes.setRange(headerSize, bytes.length, payload);
    return bytes;
  }

  static BlockHeader readHeader(Uint8List data, {int offset = 0}) {
    if (offset + headerSize > data.length) {
      throw const ArchiverException(
        ArchiverError.truncatedData,
        'Block header is truncated',
      );
    }
    final header = ByteData.sublistView(data, offset, offset + headerSize);
    return BlockHeader(
      originalLength: header.getUint32(originalLengthOffset, Endian.little),
      storedLength: header.getUint32(storedLengthOffset, Endian.little),
      method: BlockMethod.fromCode(data[offset + methodOffset]),
      crc: header.getUint32(crcOffset, Endian.little),
    );
  }

  static ParsedBlock read(
    Uint8List data, {
    int offset = 0,
    int? maxBlockLength,
  }) {
    final header = readHeader(data, offset: offset);
    if (maxBlockLength != null) header.validate(maxBlockLength);
    final payloadStart = offset + headerSize;
    final payloadEnd = payloadStart + header.storedLength;
    if (payloadEnd > data.length) {
      throw const ArchiverException(
        ArchiverError.truncatedData,
        'Block payload is truncated',
      );
    }
    return ParsedBlock(
      originalLength: header.originalLength,
      storedLength: header.storedLength,
      method: header.method,
      crc: header.crc,
      payload: Uint8List.sublistView(data, payloadStart, payloadEnd),
      bytesRead: headerSize + header.storedLength,
    );
  }
}
