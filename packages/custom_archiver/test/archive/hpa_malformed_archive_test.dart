import 'dart:typed_data';

import 'package:custom_archiver/custom_archiver.dart';
import 'package:custom_archiver/src/archive/archive_layout.dart';
import 'package:test/test.dart';

import 'archive_test_support.dart';
import 'collecting_sink.dart';
import 'memory_entry_target.dart';
import 'memory_file_source.dart';

const _unpacker = HpaUnpacker();

int _pathOffset(int entryIndex, List<String> pathsBefore) {
  var offset = ArchiveLayout.headerSize;
  for (final path in pathsBefore.take(entryIndex)) {
    offset += 1 + 2 + path.length + 1 + 8 + 13 + 1 + 4 + 4;
  }
  return offset + 1 + 2;
}

void main() {
  group('malformed archives', () {
    test('rejects bytes after the end of the archive', () async {
      final bytes = await packToBytes([
        MemoryFileSource('a.txt', [1, 2, 3])
      ]);
      final extended = Uint8List(bytes.length + 1)
        ..setRange(0, bytes.length, bytes);
      await expectLater(unpackToTarget(extended), invalidFormat);
    });

    test('rejects an unknown entry marker', () async {
      final bytes = await packToBytes([const DirectorySource('d')]);
      bytes[ArchiveLayout.headerSize] = 0x02;
      final target = MemoryEntryTarget();
      await expectLater(
        _unpacker.unpack(Stream.value(bytes), target),
        invalidFormat,
      );
      expect(target.createDirectoryCount, 0);
      await target.dispose();
    });

    test('rejects a path that is not valid UTF-8 and keeps the cause',
        () async {
      final bytes = await packToBytes([
        MemoryFileSource('abc', [1])
      ]);
      bytes.setRange(_pathOffset(0, const []), _pathOffset(0, const []) + 3,
          [0xFF, 0xFE, 0xFD]);
      final target = MemoryEntryTarget();
      await expectLater(
        _unpacker.unpack(Stream.value(bytes), target),
        throwsA(
          isA<ArchiverException>()
              .having((e) => e.code, 'code', ArchiverError.invalidFormat)
              .having((e) => e.cause, 'cause', isA<FormatException>()),
        ),
      );
      expect(target.createCount, 0);
      await target.dispose();
    });

    test('rejects a duplicate path inside the archive', () async {
      final bytes = await packToBytes([
        MemoryFileSource('a.txt', [1]),
        MemoryFileSource('b.txt', [2]),
      ]);
      final offset = _pathOffset(1, const ['a.txt', 'b.txt']);
      bytes.setRange(offset, offset + 5, 'a.txt'.codeUnits);
      final target = MemoryEntryTarget();
      await expectLater(
        _unpacker.unpack(Stream.value(bytes), target),
        invalidFormat,
      );
      expect(target.createCount, 1);
      await target.dispose();
    });

    test('rejects a path that differs from an earlier one only by case',
        () async {
      final bytes = await packToBytes([
        MemoryFileSource('a.txt', [1]),
        MemoryFileSource('b.txt', [2]),
      ]);
      final offset = _pathOffset(1, const ['a.txt', 'b.txt']);
      bytes.setRange(offset, offset + 5, 'A.TXT'.codeUnits);
      await expectLater(unpackToTarget(bytes), invalidFormat);
    });

    test('rejects a directory entry with a non-zero originalSize', () async {
      final bytes = await packToBytes([const DirectorySource('d')]);
      bytes[ArchiveLayout.headerSize + 1 + 2 + 1 + 1] = 1;
      final target = MemoryEntryTarget();
      await expectLater(
        _unpacker.unpack(Stream.value(bytes), target),
        invalidFormat,
      );
      expect(target.createDirectoryCount, 0);
      await target.dispose();
    });

    test('cancels in the middle of a large file between blocks', () async {
      const blockLength = 1000;
      final data = Uint8List.fromList(
        List<int>.generate(blockLength * 3 + 10, (i) => (i * 13) & 0xFF),
      );
      final sink = CollectingSink();
      await const HpaPacker(maxBlockLength: blockLength)
          .pack([MemoryFileSource('big.bin', data)], sink);
      final bytes = sink.bytes;
      await sink.close();
      final token = CancellationToken();
      final target = MemoryEntryTarget();
      var blocks = 0;
      await expectLater(
        const HpaUnpacker(maxBlockLength: blockLength).unpack(
          Stream.value(bytes),
          target,
          cancellationToken: token,
          onProgress: (_) {
            blocks++;
            token.cancel();
          },
        ),
        cancelled,
      );
      expect(blocks, 1);
      expect(target.abortCount, 1);
      await target.dispose();
    });
  });

  group('HpaPacker with sources of the wrong length', () {
    Future<void> expectPackFails(MemoryFileSource source) async {
      final sink = CollectingSink();
      await expectLater(
        const HpaPacker(maxBlockLength: 100).pack([source], sink),
        sizeMismatch,
      );
      await expectLater(unpackToTarget(sink.bytes), truncated);
      await sink.close();
    }

    test('fails when the source yields more bytes than declared', () async {
      await expectPackFails(
        MemoryFileSource('a.bin', List.filled(250, 5), length: 150),
      );
    });

    test('fails when the source yields fewer bytes than declared', () async {
      await expectPackFails(
        MemoryFileSource('a.bin', List.filled(150, 5), length: 250),
      );
    });

    test('cancels in the middle of a large file between blocks', () async {
      final token = CancellationToken();
      final sink = CollectingSink();
      var blocks = 0;
      await expectLater(
        const HpaPacker(maxBlockLength: 100).pack(
          [MemoryFileSource('a.bin', List.filled(450, 5))],
          sink,
          cancellationToken: token,
          onProgress: (_) {
            blocks++;
            token.cancel();
          },
        ),
        cancelled,
      );
      expect(blocks, 1);
      await sink.close();
    });
  });
}
