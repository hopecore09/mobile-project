import 'dart:typed_data';

import 'package:custom_archiver/custom_archiver.dart';
import 'package:custom_archiver/src/archive/archive_layout.dart';
import 'package:custom_archiver/src/archive/archive_writer.dart';
import 'package:custom_archiver/src/codec/block/block_frame.dart';
import 'package:custom_archiver/src/codec/block/block_method.dart';
import 'package:custom_archiver/src/format/block_limits.dart';
import 'package:test/test.dart';

import 'collecting_sink.dart';
import 'memory_entry_target.dart';
import 'memory_file_source.dart';

const _packer = HpaPacker();
const _unpacker = HpaUnpacker();

final _cancelled = throwsA(
  isA<ArchiverException>().having(
    (e) => e.code,
    'code',
    ArchiverError.cancelled,
  ),
);

final _crcMismatch = throwsA(
  isA<ArchiverException>().having(
    (e) => e.code,
    'code',
    ArchiverError.crcMismatch,
  ),
);

final _invalidFormat = throwsA(
  isA<ArchiverException>().having(
    (e) => e.code,
    'code',
    ArchiverError.invalidFormat,
  ),
);

final _sizeMismatch = throwsA(
  isA<ArchiverException>().having(
    (e) => e.code,
    'code',
    ArchiverError.sizeMismatch,
  ),
);

final _truncated = throwsA(
  isA<ArchiverException>().having(
    (e) => e.code,
    'code',
    ArchiverError.truncatedData,
  ),
);

final _unsafePath = throwsA(
  isA<ArchiverException>().having(
    (e) => e.code,
    'code',
    ArchiverError.unsafePath,
  ),
);

Future<Uint8List> _pack(List<PackSource> sources) async {
  final sink = CollectingSink();
  await _packer.pack(sources, sink);
  final bytes = sink.bytes;
  await sink.close();
  return bytes;
}

Future<MemoryEntryTarget> _unpack(List<int> bytes) async {
  final target = MemoryEntryTarget();
  try {
    await _unpacker.unpack(Stream.value(bytes), target);
    await target.dispose();
    return target;
  } on Object {
    await target.dispose();
    rethrow;
  }
}

Uint8List _repeat(int byte, int length) =>
    Uint8List.fromList(List<int>.filled(length, byte));

void _setUint32(Uint8List bytes, int offset, int value) {
  bytes[offset] = value & 0xFF;
  bytes[offset + 1] = (value >> 8) & 0xFF;
  bytes[offset + 2] = (value >> 16) & 0xFF;
  bytes[offset + 3] = (value >> 24) & 0xFF;
}

void _setUint64(Uint8List bytes, int offset, int value) {
  var remaining = value;
  for (var i = 0; i < 8; i++) {
    bytes[offset + i] = remaining & 0xFF;
    remaining >>= 8;
  }
}

int _blockHeaderOffset(String path) =>
    ArchiveLayout.headerSize + 1 + 2 + path.length + 1 + 8;

void main() {
  group('HpaPacker and HpaUnpacker', () {
    test('round-trips an empty file', () async {
      final target = await _unpack(await _pack([
        MemoryFileSource('empty.txt', const []),
      ]));
      expect(target.files['empty.txt'], isEmpty);
      expect(target.directories, isEmpty);
    });

    test('round-trips an empty directory', () async {
      final target = await _unpack(await _pack([
        const DirectorySource('photos'),
      ]));
      expect(target.directories, ['photos']);
      expect(target.files, isEmpty);
    });

    test('round-trips a nested directory and file', () async {
      final target = await _unpack(await _pack([
        const DirectorySource('docs'),
        MemoryFileSource('docs/readme.txt', [1, 2, 3]),
      ]));
      expect(target.directories, ['docs']);
      expect(target.files['docs/readme.txt'], [1, 2, 3]);
    });

    test('round-trips multiple files over 64 KiB', () async {
      final large = _repeat(0x41, BlockLimits.maxBlockLength + 100);
      final target = await _unpack(await _pack([
        MemoryFileSource('big.bin', large),
        MemoryFileSource('small.bin', [9, 8, 7]),
      ]));
      expect(target.files['big.bin'], large);
      expect(target.files['small.bin'], [9, 8, 7]);
    });

    test('cancels between entries', () async {
      final token = CancellationToken();
      final sink = CollectingSink();
      await expectLater(
        _packer.pack(
          [
            MemoryFileSource('a.txt', [1]),
            MemoryFileSource('b.txt', [2]),
          ],
          sink,
          cancellationToken: token,
          onProgress: (progress) {
            if (progress.entriesCompleted == 1) token.cancel();
          },
        ),
        _cancelled,
      );
      await sink.close();
    });

    test('rejects a corrupted file CRC', () async {
      final bytes = await _pack([
        MemoryFileSource('a.txt', [1, 2, 3, 4])
      ]);
      bytes[bytes.length - 1 - 1] ^= 0xFF;
      await expectLater(_unpack(bytes), _crcMismatch);
    });

    test('rejects truncated data', () async {
      final bytes = await _pack([
        MemoryFileSource('a.txt', [1, 2, 3, 4])
      ]);
      await expectLater(
        _unpack(bytes.sublist(0, bytes.length - 3)),
        _truncated,
      );
    });

    test('rejects an unsafe path before create', () async {
      final sink = CollectingSink();
      ArchiveWriter(sink)
        ..writeHeader(entryCount: 1, totalOriginalSize: 0)
        ..writeEntryStart(
          path: '../evil.txt',
          type: EntryType.file,
          originalSize: 0,
        )
        ..writeTerminator()
        ..writeFileCrc(0)
        ..writeEnd();
      final bytes = sink.bytes;
      await sink.close();
      final target = MemoryEntryTarget();
      await expectLater(
          _unpacker.unpack(Stream.value(bytes), target), _unsafePath);
      expect(target.createCount, 0);
      await target.dispose();
    });

    test('rejects too many entries before create', () async {
      final bytes = await _pack([
        MemoryFileSource('a.txt', [1])
      ]);
      _setUint32(bytes, ArchiveLayout.entryCountOffset, 0);
      final target = MemoryEntryTarget();
      await expectLater(
          _unpacker.unpack(Stream.value(bytes), target), _invalidFormat);
      expect(target.createCount, 0);
      await target.dispose();
    });

    test('rejects too few entries', () async {
      final bytes = await _pack([
        MemoryFileSource('a.txt', [1])
      ]);
      _setUint32(bytes, ArchiveLayout.entryCountOffset, 2);
      await expectLater(_unpack(bytes), _invalidFormat);
    });

    test('rejects a totalOriginalSize overflow before create', () async {
      final bytes = await _pack([
        MemoryFileSource('a.txt', [1, 2, 3, 4, 5])
      ]);
      _setUint64(bytes, ArchiveLayout.totalOriginalSizeOffset, 3);
      final target = MemoryEntryTarget();
      await expectLater(
          _unpacker.unpack(Stream.value(bytes), target), _sizeMismatch);
      expect(target.createCount, 0);
      await target.dispose();
    });

    test('rejects a totalOriginalSize mismatch at the end', () async {
      final bytes = await _pack([
        MemoryFileSource('a.txt', [1, 2, 3]),
        const DirectorySource('empty'),
      ]);
      _setUint64(bytes, ArchiveLayout.totalOriginalSizeOffset, 30);
      final target = MemoryEntryTarget();
      await expectLater(
          _unpacker.unpack(Stream.value(bytes), target), _sizeMismatch);
      expect(target.createCount, 1);
      expect(target.createDirectoryCount, 1);
      await target.dispose();
    });

    test('rethrows an onProgress error as the same object and aborts once',
        () async {
      final bytes =
          await _pack([MemoryFileSource('a.txt', List.filled(200, 7))]);
      final target = MemoryEntryTarget();
      final error = StateError('progress failed');
      try {
        await _unpacker.unpack(
          Stream.value(bytes),
          target,
          onProgress: (_) => throw error,
        );
        fail('expected the progress error');
      } on Object catch (caught) {
        expect(identical(caught, error), isTrue);
      }
      expect(target.abortCount, 1);
      await target.dispose();
    });

    test('does not abort when onProgress throws after the file is closed',
        () async {
      final bytes = await _pack([
        MemoryFileSource('a.txt', [1, 2, 3])
      ]);
      final target = MemoryEntryTarget();
      final error = StateError('late progress failure');
      var calls = 0;
      await expectLater(
        _unpacker.unpack(
          Stream.value(bytes),
          target,
          onProgress: (progress) {
            calls++;
            if (progress.entriesCompleted == 1) throw error;
          },
        ),
        throwsA(same(error)),
      );
      expect(calls, 2);
      expect(target.abortCount, 0);
      await target.dispose();
    });

    test('keeps the original error when abort throws', () async {
      final bytes = await _pack([
        MemoryFileSource('a.txt', [1, 2, 3, 4])
      ]);
      bytes[bytes.length - 2] ^= 0xFF;
      final target = MemoryEntryTarget()
        ..abortError = StateError('abort failed');
      await expectLater(
          _unpacker.unpack(Stream.value(bytes), target), _crcMismatch);
      expect(target.abortCount, 1);
      await target.dispose();
    });

    group('block header validation before the payload', () {
      const path = 'a.txt';
      final blockOffset = _blockHeaderOffset(path);

      Future<Uint8List> packed(int length) =>
          _pack([MemoryFileSource(path, List.filled(length, 7))]);

      test('rejects a storedLength of 0xFFFFFFFF without reading it', () async {
        final bytes = await packed(4096);
        _setUint32(
            bytes, blockOffset + BlockFrame.storedLengthOffset, 0xFFFFFFFF);
        final target = MemoryEntryTarget();
        await expectLater(
            _unpacker.unpack(Stream.value(bytes), target), _invalidFormat);
        expect(target.abortCount, 1);
        await target.dispose();
      });

      test('rejects a compressed block larger than its original data',
          () async {
        final bytes = await packed(4096);
        expect(bytes[blockOffset + BlockFrame.methodOffset],
            BlockMethod.compressed.code);
        _setUint32(bytes, blockOffset + BlockFrame.storedLengthOffset, 5000);
        await expectLater(_unpack(bytes), _invalidFormat);
      });

      test('rejects a stored block whose lengths differ', () async {
        final bytes = await packed(10);
        expect(bytes[blockOffset + BlockFrame.methodOffset],
            BlockMethod.stored.code);
        _setUint32(bytes, blockOffset + BlockFrame.storedLengthOffset, 11);
        await expectLater(_unpack(bytes), _invalidFormat);
      });

      test('rejects an originalLength above maxBlockLength', () async {
        final bytes = await packed(4096);
        await expectLater(
          const HpaUnpacker(maxBlockLength: 1024)
              .unpack(Stream.value(bytes), MemoryEntryTarget()),
          _invalidFormat,
        );
      });
    });

    group('uint64 sizes with the top bit set', () {
      test('rejects a negative totalOriginalSize before create', () async {
        final bytes = await _pack([
          MemoryFileSource('a.txt', [1])
        ]);
        bytes[ArchiveLayout.totalOriginalSizeOffset + 7] = 0x80;
        final target = MemoryEntryTarget();
        await expectLater(
            _unpacker.unpack(Stream.value(bytes), target), _invalidFormat);
        expect(target.createCount, 0);
        await target.dispose();
      });

      test('rejects a negative file originalSize before create', () async {
        final bytes = await _pack([
          MemoryFileSource('a.txt', [1])
        ]);
        bytes[_blockHeaderOffset('a.txt') - 1] = 0x80;
        final target = MemoryEntryTarget();
        await expectLater(
            _unpacker.unpack(Stream.value(bytes), target), _invalidFormat);
        expect(target.createCount, 0);
        await target.dispose();
      });

      test('rejects a negative directory originalSize', () async {
        final bytes = await _pack([const DirectorySource('d')]);
        bytes[ArchiveLayout.headerSize + 1 + 2 + 1 + 1 + 7] = 0x80;
        final target = MemoryEntryTarget();
        await expectLater(
            _unpacker.unpack(Stream.value(bytes), target), _invalidFormat);
        expect(target.createDirectoryCount, 0);
        await target.dispose();
      });
    });
  });
}
