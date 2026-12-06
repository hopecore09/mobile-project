import 'dart:typed_data';

import '../api/archiver_error.dart';
import '../api/archiver_exception.dart';

abstract final class ArchiveLayout {
  static const List<int> magic = [0x48, 0x50, 0x41, 0x31];
  static const int version = 1;
  static const int headerSize = 17;
  static const int versionOffset = 4;
  static const int entryCountOffset = 5;
  static const int totalOriginalSizeOffset = 9;
  static const int entryMarker = 0x01;
  static const int endMarker = 0x00;
  static const int terminator = 0;
  static const int terminatorSize = 4;
  static const int crcSize = 4;

  static bool hasMagic(List<int> bytes) {
    if (bytes.length < magic.length) return false;
    for (var i = 0; i < magic.length; i++) {
      if (bytes[i] != magic[i]) return false;
    }
    return true;
  }

  static Uint8List uint16(int value) {
    final bytes = Uint8List(2);
    bytes[0] = value & 0xFF;
    bytes[1] = (value >> 8) & 0xFF;
    return bytes;
  }

  static Uint8List uint32(int value) {
    final bytes = Uint8List(4);
    bytes[0] = value & 0xFF;
    bytes[1] = (value >> 8) & 0xFF;
    bytes[2] = (value >> 16) & 0xFF;
    bytes[3] = (value >> 24) & 0xFF;
    return bytes;
  }

  static Uint8List uint64(int value) {
    final bytes = Uint8List(8);
    var remaining = value;
    for (var i = 0; i < 8; i++) {
      bytes[i] = remaining & 0xFF;
      remaining >>= 8;
    }
    return bytes;
  }

  static int readUint16(List<int> bytes, int offset) =>
      bytes[offset] | (bytes[offset + 1] << 8);

  static int readUint32(List<int> bytes, int offset) =>
      bytes[offset] |
      (bytes[offset + 1] << 8) |
      (bytes[offset + 2] << 16) |
      (bytes[offset + 3] << 24);

  static int readUint64(List<int> bytes, int offset) {
    var value = 0;
    for (var i = 7; i >= 0; i--) {
      value = (value << 8) | bytes[offset + i];
    }
    if (value < 0) {
      throw const ArchiverException(
        ArchiverError.invalidFormat,
        'Size field exceeds the supported maximum of 2^63 - 1',
      );
    }
    return value;
  }
}
