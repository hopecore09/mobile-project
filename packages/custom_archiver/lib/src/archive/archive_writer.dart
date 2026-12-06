import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../api/entry_type.dart';
import 'archive_layout.dart';

class ArchiveWriter {
  final StreamSink<List<int>> _output;

  ArchiveWriter(this._output);

  Future<void> flush() {
    final output = _output;
    return output is IOSink ? output.flush() : Future<void>.value();
  }

  void writeHeader({
    required int entryCount,
    required int totalOriginalSize,
  }) {
    final bytes = Uint8List(ArchiveLayout.headerSize);
    bytes.setAll(0, ArchiveLayout.magic);
    bytes[ArchiveLayout.versionOffset] = ArchiveLayout.version;
    bytes.setRange(
      ArchiveLayout.entryCountOffset,
      ArchiveLayout.entryCountOffset + 4,
      ArchiveLayout.uint32(entryCount),
    );
    bytes.setRange(
      ArchiveLayout.totalOriginalSizeOffset,
      ArchiveLayout.totalOriginalSizeOffset + 8,
      ArchiveLayout.uint64(totalOriginalSize),
    );
    _output.add(bytes);
  }

  void writeEntryStart({
    required String path,
    required EntryType type,
    required int originalSize,
  }) {
    final pathBytes = utf8.encode(path);
    final bytes = Uint8List(1 + 2 + pathBytes.length + 1 + 8);
    var offset = 0;
    bytes[offset++] = ArchiveLayout.entryMarker;
    bytes[offset++] = pathBytes.length & 0xFF;
    bytes[offset++] = (pathBytes.length >> 8) & 0xFF;
    bytes.setRange(offset, offset + pathBytes.length, pathBytes);
    offset += pathBytes.length;
    bytes[offset++] = type.code;
    bytes.setRange(offset, offset + 8, ArchiveLayout.uint64(originalSize));
    _output.add(bytes);
  }

  void writeBlock(List<int> framedBlock) {
    _output.add(framedBlock);
  }

  void writeTerminator() {
    _output.add(ArchiveLayout.uint32(ArchiveLayout.terminator));
  }

  void writeFileCrc(int crc) {
    _output.add(ArchiveLayout.uint32(crc));
  }

  void writeEnd() {
    _output.add([ArchiveLayout.endMarker]);
  }
}
