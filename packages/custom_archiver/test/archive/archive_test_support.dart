import 'dart:typed_data';

import 'package:custom_archiver/custom_archiver.dart';
import 'package:custom_archiver/src/archive/archive_layout.dart';
import 'package:test/test.dart';

import 'collecting_sink.dart';
import 'memory_entry_target.dart';

final cancelled = throwsA(
  isA<ArchiverException>().having(
    (e) => e.code,
    'code',
    ArchiverError.cancelled,
  ),
);

final crcMismatch = throwsA(
  isA<ArchiverException>().having(
    (e) => e.code,
    'code',
    ArchiverError.crcMismatch,
  ),
);

final invalidFormat = throwsA(
  isA<ArchiverException>().having(
    (e) => e.code,
    'code',
    ArchiverError.invalidFormat,
  ),
);

final sizeMismatch = throwsA(
  isA<ArchiverException>().having(
    (e) => e.code,
    'code',
    ArchiverError.sizeMismatch,
  ),
);

final truncated = throwsA(
  isA<ArchiverException>().having(
    (e) => e.code,
    'code',
    ArchiverError.truncatedData,
  ),
);

final unsafePath = throwsA(
  isA<ArchiverException>().having(
    (e) => e.code,
    'code',
    ArchiverError.unsafePath,
  ),
);

Future<Uint8List> packToBytes(List<PackSource> sources) async {
  final sink = CollectingSink();
  await const HpaPacker().pack(sources, sink);
  final bytes = sink.bytes;
  await sink.close();
  return bytes;
}

Future<MemoryEntryTarget> unpackToTarget(List<int> bytes) async {
  final target = MemoryEntryTarget();
  try {
    await const HpaUnpacker().unpack(Stream.value(bytes), target);
    await target.dispose();
    return target;
  } on Object {
    await target.dispose();
    rethrow;
  }
}

Uint8List repeatBytes(int byte, int length) =>
    Uint8List.fromList(List<int>.filled(length, byte));

void setUint32(Uint8List bytes, int offset, int value) {
  bytes[offset] = value & 0xFF;
  bytes[offset + 1] = (value >> 8) & 0xFF;
  bytes[offset + 2] = (value >> 16) & 0xFF;
  bytes[offset + 3] = (value >> 24) & 0xFF;
}

void setUint64(Uint8List bytes, int offset, int value) {
  var remaining = value;
  for (var i = 0; i < 8; i++) {
    bytes[offset + i] = remaining & 0xFF;
    remaining >>= 8;
  }
}

int blockHeaderOffset(String path) =>
    ArchiveLayout.headerSize + 1 + 2 + path.length + 1 + 8;
