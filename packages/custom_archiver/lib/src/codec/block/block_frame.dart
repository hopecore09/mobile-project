import 'dart:typed_data';

import '../../api/archiver_error.dart';
import '../../api/archiver_exception.dart';

class ParsedBlock {
  final int originalLength;
  final int storedLength;
  final int method;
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
  static const int stored = 0;
  static const int compressed = 1;
  static const int headerSize = 13;
  static const int methodOffset = 8;

  static Uint8List write({
    required int originalLength,
    required int method,
    required int crc,
    required List<int> payload,
  }) {
    final bytes = Uint8List(headerSize + payload.length);
    final data = ByteData.sublistView(bytes);
    data.setUint32(0, originalLength, Endian.little);
    data.setUint32(4, payload.length, Endian.little);
    bytes[methodOffset] = method;
    data.setUint32(9, crc, Endian.little);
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
    final originalLength = header.getUint32(0, Endian.little);
    final storedLength = header.getUint32(4, Endian.little);
    final method = data[offset + methodOffset];
    final crc = header.getUint32(9, Endian.little);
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
