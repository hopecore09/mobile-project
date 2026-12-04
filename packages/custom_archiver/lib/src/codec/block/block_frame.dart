import 'dart:typed_data';

import '../../api/archiver_error.dart';
import '../../api/archiver_exception.dart';
import 'block_method.dart';

class ParsedBlock {
  final int originalLength;
  final int storedLength;
  final BlockMethod method;
  final int crc;
  final Uint8List payload;
  final int bytesRead;

  const ParsedBlock({
    required this.originalLength,
    required this.storedLength,
    required this.method,
    required this.crc,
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

  static ParsedBlock read(Uint8List data, {int offset = 0}) {
    if (offset + headerSize > data.length) {
      throw const ArchiverException(
        ArchiverError.truncatedData,
        'Block header is truncated',
      );
    }
    final header = ByteData.sublistView(data, offset, offset + headerSize);
    final originalLength =
        header.getUint32(originalLengthOffset, Endian.little);
    final storedLength = header.getUint32(storedLengthOffset, Endian.little);
    final method = BlockMethod.fromCode(data[offset + methodOffset]);
    final crc = header.getUint32(crcOffset, Endian.little);
    final payloadStart = offset + headerSize;
    final payloadEnd = payloadStart + storedLength;
    if (payloadEnd > data.length) {
      throw const ArchiverException(
        ArchiverError.truncatedData,
        'Block payload is truncated',
      );
    }
    return ParsedBlock(
      originalLength: originalLength,
      storedLength: storedLength,
      method: method,
      crc: crc,
      payload: Uint8List.sublistView(data, payloadStart, payloadEnd),
      bytesRead: headerSize + storedLength,
    );
  }
}
