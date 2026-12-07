import 'dart:typed_data';

import 'package:custom_archiver/custom_archiver.dart';
import 'package:custom_archiver/src/archive/archive_layout.dart';
import 'package:custom_archiver/src/archive/archive_writer.dart';
import 'package:custom_archiver/src/codec/block/block_frame.dart';
import 'package:custom_archiver/src/codec/block/block_method.dart';
import 'package:custom_archiver/src/format/block_limits.dart';
import 'package:test/test.dart';

import 'archive_test_support.dart';
import 'collecting_sink.dart';
import 'memory_entry_target.dart';
import 'memory_file_source.dart';

const _packer = HpaPacker();
const _unpacker = HpaUnpacker();

void main() {
  group('HpaPacker and HpaUnpacker', () {
    test('round-trips an empty file', () async {
      final target = await unpackToTarget(await packToBytes([
        MemoryFileSource('empty.txt', const []),
      ]));
      expect(target.files['empty.txt'], isEmpty);
      expect(target.directories, isEmpty);
    });

    test('round-trips an empty directory', () async {
      final target = await unpackToTarget(await packToBytes([
        const DirectorySource('photos'),
      ]));
      expect(target.directories, ['photos']);
      expect(target.files, isEmpty);
    });

    test('round-trips a nested directory and file', () async {
      final target = await unpackToTarget(await packToBytes([
        const DirectorySource('docs'),
        MemoryFileSource('docs/readme.txt', [1, 2, 3]),
      ]));
      expect(target.directories, ['docs']);
      expect(target.files['docs/readme.txt'], [1, 2, 3]);
    });

    test('round-trips multiple files over 64 KiB', () async {
      final large = repeatBytes(0x41, BlockLimits.maxBlockLength + 100);
      final target = await unpackToTarget(await packToBytes([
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
        cancelled,
      );
      await sink.close();
    });

    test('rejects a corrupted file CRC', () async {
      final bytes = await packToBytes([
        MemoryFileSource('a.txt', [1, 2, 3, 4])
      ]);
      bytes[bytes.length - 1 - 1] ^= 0xFF;
      await expectLater(unpackToTarget(bytes), crcMismatch);
    });

    test('rejects truncated data', () async {
      final bytes = await packToBytes([
        MemoryFileSource('a.txt', [1, 2, 3, 4])
      ]);
      await expectLater(
        unpackToTarget(bytes.sublist(0, bytes.length - 3)),
        truncated,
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
          _unpacker.unpack(Stream.value(bytes), target), unsafePath);
      expect(target.createCount, 0);
      await target.dispose();
    });

    test('rejects too many entries before create', () async {
      final bytes = await packToBytes([
        MemoryFileSource('a.txt', [1])
      ]);
      setUint32(bytes, ArchiveLayout.entryCountOffset, 0);
      final target = MemoryEntryTarget();
      await expectLater(
          _unpacker.unpack(Stream.value(bytes), target), invalidFormat);
      expect(target.createCount, 0);
      await target.dispose();
    });

    test('rejects too few entries', () async {
      final bytes = await packToBytes([
        MemoryFileSource('a.txt', [1])
      ]);
      setUint32(bytes, ArchiveLayout.entryCountOffset, 2);
      await expectLater(unpackToTarget(bytes), invalidFormat);
    });

    test('rejects a totalOriginalSize overflow before create', () async {
      final bytes = await packToBytes([
        MemoryFileSource('a.txt', [1, 2, 3, 4, 5])
      ]);
      setUint64(bytes, ArchiveLayout.totalOriginalSizeOffset, 3);
      final target = MemoryEntryTarget();
      await expectLater(
          _unpacker.unpack(Stream.value(bytes), target), sizeMismatch);
      expect(target.createCount, 0);
      await target.dispose();
    });

    test('rejects a totalOriginalSize mismatch at the end', () async {
      final bytes = await packToBytes([
        MemoryFileSource('a.txt', [1, 2, 3]),
        const DirectorySource('empty'),
      ]);
      setUint64(bytes, ArchiveLayout.totalOriginalSizeOffset, 30);
      final target = MemoryEntryTarget();
      await expectLater(
          _unpacker.unpack(Stream.value(bytes), target), sizeMismatch);
      expect(target.createCount, 1);
      expect(target.createDirectoryCount, 1);
      await target.dispose();
    });

    test('rethrows an onProgress error as the same object and aborts once',
        () async {
      final bytes =
          await packToBytes([MemoryFileSource('a.txt', List.filled(200, 7))]);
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
      final bytes = await packToBytes([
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
      final bytes = await packToBytes([
        MemoryFileSource('a.txt', [1, 2, 3, 4])
      ]);
      bytes[bytes.length - 2] ^= 0xFF;
      final target = MemoryEntryTarget()
        ..abortError = StateError('abort failed');
      await expectLater(
          _unpacker.unpack(Stream.value(bytes), target), crcMismatch);
      expect(target.abortCount, 1);
      await target.dispose();
    });

    group('block header validation before the payload', () {
      const path = 'a.txt';
      final blockOffset = blockHeaderOffset(path);

      Future<Uint8List> packed(int length) =>
          packToBytes([MemoryFileSource(path, List.filled(length, 7))]);

      test('rejects a storedLength of 0xFFFFFFFF without reading it', () async {
        final bytes = await packed(4096);
        setUint32(
            bytes, blockOffset + BlockFrame.storedLengthOffset, 0xFFFFFFFF);
        final target = MemoryEntryTarget();
        await expectLater(
            _unpacker.unpack(Stream.value(bytes), target), invalidFormat);
        expect(target.abortCount, 1);
        await target.dispose();
      });

      test('rejects a compressed block larger than its original data',
          () async {
        final bytes = await packed(4096);
        expect(bytes[blockOffset + BlockFrame.methodOffset],
            BlockMethod.compressed.code);
        setUint32(bytes, blockOffset + BlockFrame.storedLengthOffset, 5000);
        await expectLater(unpackToTarget(bytes), invalidFormat);
      });

      test('rejects a stored block whose lengths differ', () async {
        final bytes = await packed(10);
        expect(bytes[blockOffset + BlockFrame.methodOffset],
            BlockMethod.stored.code);
        setUint32(bytes, blockOffset + BlockFrame.storedLengthOffset, 11);
        await expectLater(unpackToTarget(bytes), invalidFormat);
      });

      test('rejects an originalLength above maxBlockLength', () async {
        final bytes = await packed(4096);
        await expectLater(
          const HpaUnpacker(maxBlockLength: 1024)
              .unpack(Stream.value(bytes), MemoryEntryTarget()),
          invalidFormat,
        );
      });
    });

    group('uint64 sizes with the top bit set', () {
      test('rejects a negative totalOriginalSize before create', () async {
        final bytes = await packToBytes([
          MemoryFileSource('a.txt', [1])
        ]);
        bytes[ArchiveLayout.totalOriginalSizeOffset + 7] = 0x80;
        final target = MemoryEntryTarget();
        await expectLater(
            _unpacker.unpack(Stream.value(bytes), target), invalidFormat);
        expect(target.createCount, 0);
        await target.dispose();
      });

      test('rejects a negative file originalSize before create', () async {
        final bytes = await packToBytes([
          MemoryFileSource('a.txt', [1])
        ]);
        bytes[blockHeaderOffset('a.txt') - 1] = 0x80;
        final target = MemoryEntryTarget();
        await expectLater(
            _unpacker.unpack(Stream.value(bytes), target), invalidFormat);
        expect(target.createCount, 0);
        await target.dispose();
      });

      test('rejects a negative directory originalSize', () async {
        final bytes = await packToBytes([const DirectorySource('d')]);
        bytes[ArchiveLayout.headerSize + 1 + 2 + 1 + 1 + 7] = 0x80;
        final target = MemoryEntryTarget();
        await expectLater(
            _unpacker.unpack(Stream.value(bytes), target), invalidFormat);
        expect(target.createDirectoryCount, 0);
        await target.dispose();
      });
    });

    group('abort after a failed file', () {
      Future<void> expectAborted(
        Uint8List bytes,
        Matcher error, {
        String path = 'a.txt',
      }) async {
        final target = MemoryEntryTarget();
        await expectLater(
          _unpacker.unpack(Stream.value(bytes), target),
          error,
        );
        expect(target.abortCount, 1);
        expect(target.sinkFor(path)!.isClosed, isTrue);
        expect(target.files.containsKey(path), isFalse);
        await target.dispose();
        expect(target.files.containsKey(path), isFalse);
      }

      test('closes the sink and drops the file after a CRC error', () async {
        final bytes = await packToBytes([
          MemoryFileSource('a.txt', [1, 2, 3, 4])
        ]);
        bytes[bytes.length - 2] ^= 0xFF;
        await expectAborted(bytes, crcMismatch);
      });

      test('closes the sink and drops the file after a size mismatch',
          () async {
        final bytes = await packToBytes([
          MemoryFileSource('a.txt', [1, 2, 3, 4])
        ]);
        setUint64(bytes, ArchiveLayout.totalOriginalSizeOffset, 5);
        setUint64(bytes, blockHeaderOffset('a.txt') - 8, 5);
        await expectAborted(bytes, sizeMismatch);
      });
    });

    group('blocks exceeding the declared originalSize', () {
      test('rejects the first block before writing or reading its payload',
          () async {
        final bytes = await packToBytes(
            [MemoryFileSource('a.txt', List.filled(4096, 7))]);
        setUint64(bytes, ArchiveLayout.totalOriginalSizeOffset, 10);
        setUint64(bytes, blockHeaderOffset('a.txt') - 8, 10);
        final target = MemoryEntryTarget();
        await expectLater(
          _unpacker.unpack(Stream.value(bytes), target),
          sizeMismatch,
        );
        expect(target.sinkFor('a.txt')!.bytes, isEmpty);
        expect(target.abortCount, 1);
        await target.dispose();
      });

      test('writes only the blocks that fit before rejecting the next one',
          () async {
        const blockLength = 100;
        final sink = CollectingSink();
        await const HpaPacker(maxBlockLength: blockLength)
            .pack([MemoryFileSource('a.bin', List.filled(250, 9))], sink);
        final bytes = sink.bytes;
        await sink.close();
        setUint64(bytes, ArchiveLayout.totalOriginalSizeOffset, 150);
        setUint64(bytes, blockHeaderOffset('a.bin') - 8, 150);
        final target = MemoryEntryTarget();
        await expectLater(
          const HpaUnpacker(maxBlockLength: blockLength)
              .unpack(Stream.value(bytes), target),
          sizeMismatch,
        );
        expect(target.sinkFor('a.bin')!.bytes, List.filled(100, 9));
        expect(target.abortCount, 1);
        await target.dispose();
      });

      test('does not read the payload of the offending block', () async {
        final bytes = await packToBytes(
            [MemoryFileSource('a.txt', List.filled(4096, 7))]);
        setUint64(bytes, ArchiveLayout.totalOriginalSizeOffset, 10);
        setUint64(bytes, blockHeaderOffset('a.txt') - 8, 10);
        final headerEnd = blockHeaderOffset('a.txt') + BlockFrame.headerSize;
        var served = 0;
        final stream = Stream<List<int>>.fromIterable([
          for (var i = 0; i < headerEnd; i++) [bytes[i]],
          bytes.sublist(headerEnd),
        ]).map((chunk) {
          served += chunk.length;
          return chunk;
        });
        final target = MemoryEntryTarget();
        await expectLater(_unpacker.unpack(stream, target), sizeMismatch);
        expect(served, lessThanOrEqualTo(headerEnd + 1));
        await target.dispose();
      });
    });
  });
}
