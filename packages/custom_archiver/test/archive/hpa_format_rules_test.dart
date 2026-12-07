import 'dart:async';
import 'dart:typed_data';

import 'package:custom_archiver/custom_archiver.dart';
import 'package:custom_archiver/src/archive/archive_layout.dart';
import 'package:custom_archiver/src/archive/archive_writer.dart';
import 'package:custom_archiver/src/codec/block/block_encoder.dart';
import 'package:test/test.dart';

import 'archive_test_support.dart';
import 'collecting_sink.dart';
import 'memory_entry_target.dart';
import 'memory_file_source.dart';

const _unpacker = HpaUnpacker();

class _FailingSink implements StreamSink<List<int>> {
  final Error error;
  final Completer<void> _done = Completer<void>();

  _FailingSink(this.error);

  @override
  void add(List<int> data) => throw error;

  @override
  void addError(Object error, [StackTrace? stackTrace]) {}

  @override
  Future<void> addStream(Stream<List<int>> stream) => stream.forEach(add);

  @override
  Future<void> close() {
    if (!_done.isCompleted) _done.complete();
    return _done.future;
  }

  @override
  Future<void> get done => _done.future;
}

int _entryStartSize(String path) => 1 + 2 + path.length + 1 + 8;

Future<Uint8List> _craft(
  List<(String, EntryType)> entries,
) async {
  final sink = CollectingSink();
  final writer = ArchiveWriter(sink)
    ..writeHeader(entryCount: entries.length, totalOriginalSize: 0);
  for (final (path, type) in entries) {
    writer.writeEntryStart(path: path, type: type, originalSize: 0);
    if (type == EntryType.file) {
      writer
        ..writeTerminator()
        ..writeFileCrc(0);
    }
  }
  writer.writeEnd();
  final bytes = sink.bytes;
  await sink.close();
  return bytes;
}

void main() {
  group('entry types', () {
    test('rejects an unknown entryType before creating anything', () async {
      final bytes = await packToBytes([const DirectorySource('d')]);
      bytes[ArchiveLayout.headerSize + 1 + 2 + 1] = 2;
      final target = MemoryEntryTarget();
      await expectLater(
        _unpacker.unpack(Stream.value(bytes), target),
        invalidFormat,
      );
      expect(target.createCount + target.createDirectoryCount, 0);
      await target.dispose();
    });
  });

  group('HpaPacker input validation', () {
    test('refuses an unsafe source path and writes nothing', () async {
      final sink = CollectingSink();
      await expectLater(
        const HpaPacker().pack([
          MemoryFileSource('../evil', [1])
        ], sink),
        unsafePath,
      );
      expect(sink.bytes, isEmpty);
      await sink.close();
    });

    test('refuses a path conflict and writes nothing', () async {
      final sink = CollectingSink();
      await expectLater(
        const HpaPacker().pack([
          MemoryFileSource('a', [1]),
          MemoryFileSource('A', [2]),
        ], sink),
        invalidFormat,
      );
      expect(sink.bytes, isEmpty);
      await sink.close();
    });

    test('refuses a file used as a parent directory and writes nothing',
        () async {
      final sink = CollectingSink();
      await expectLater(
        const HpaPacker().pack([
          MemoryFileSource('a', [1]),
          MemoryFileSource('a/b', [2]),
        ], sink),
        invalidFormat,
      );
      expect(sink.bytes, isEmpty);
      await sink.close();
    });
  });

  group('file-as-parent conflicts in an archive', () {
    test('rejects a file followed by its child before creating the child',
        () async {
      final bytes = await _craft([
        ('a', EntryType.file),
        ('a/b', EntryType.file),
      ]);
      final target = MemoryEntryTarget();
      await expectLater(
        _unpacker.unpack(Stream.value(bytes), target),
        invalidFormat,
      );
      expect(target.createCount, 1);
      await target.dispose();
    });

    test('rejects a child followed by its file before creating the file',
        () async {
      final bytes = await _craft([
        ('a/b', EntryType.file),
        ('a', EntryType.file),
      ]);
      final target = MemoryEntryTarget();
      await expectLater(
        _unpacker.unpack(Stream.value(bytes), target),
        invalidFormat,
      );
      expect(target.createCount, 1);
      await target.dispose();
    });
  });

  group('target and sink failures', () {
    test('does not call abort when create throws', () async {
      final bytes = await packToBytes([
        MemoryFileSource('a.txt', [1, 2, 3])
      ]);
      final failure = StateError('create failed');
      final target = MemoryEntryTarget()..createError = failure;
      await expectLater(
        _unpacker.unpack(Stream.value(bytes), target),
        throwsA(same(failure)),
      );
      expect(target.createCount, 1);
      expect(target.abortCount, 0);
      await target.dispose();
    });

    test('propagates a sink write error as is and aborts once', () async {
      final bytes = await packToBytes([
        MemoryFileSource('a.txt', [1, 2, 3])
      ]);
      final failure = StateError('disk full');
      final sink = _FailingSink(failure);
      final target = MemoryEntryTarget()..sinkFactory = () => sink;
      await expectLater(
        _unpacker.unpack(Stream.value(bytes), target),
        throwsA(same(failure)),
      );
      expect(target.abortCount, 1);
      await sink.close();
      await target.dispose();
    });
  });

  group('HpaPacker failures leave no complete archive', () {
    test('stops writing after onProgress throws and rethrows the same object',
        () async {
      final sink = CollectingSink();
      final failure = StateError('progress failed');
      var sizeAtFailure = -1;
      await expectLater(
        const HpaPacker(maxBlockLength: 100).pack(
          [MemoryFileSource('a.bin', List.filled(450, 3))],
          sink,
          onProgress: (_) {
            sizeAtFailure = sink.bytes.length;
            throw failure;
          },
        ),
        throwsA(same(failure)),
      );
      expect(sizeAtFailure, greaterThan(0));
      expect(sink.bytes.length, sizeAtFailure);
      await sink.close();
    });

    Uint8List expectedPrefix(String path, int length, List<int> firstBlock) {
      final builder = BytesBuilder()
        ..add(ArchiveLayout.magic)
        ..addByte(ArchiveLayout.version)
        ..add(ArchiveLayout.uint32(1))
        ..add(ArchiveLayout.uint64(length))
        ..addByte(ArchiveLayout.entryMarker)
        ..add(ArchiveLayout.uint16(path.length))
        ..add(path.codeUnits)
        ..addByte(EntryType.file.code)
        ..add(ArchiveLayout.uint64(length))
        ..add(
          const BlockEncoder(maxBlockLength: 100)
              .encode(Uint8List.fromList(firstBlock)),
        );
      return builder.toBytes();
    }

    test('writes only whole blocks when the source is longer than declared',
        () async {
      final sink = CollectingSink();
      final data = List<int>.generate(250, (i) => i % 7);
      await expectLater(
        const HpaPacker(maxBlockLength: 100).pack(
          [MemoryFileSource('a.bin', data, length: 150, chunkSize: 50)],
          sink,
        ),
        sizeMismatch,
      );
      expect(sink.bytes, expectedPrefix('a.bin', 150, data.sublist(0, 100)));
      await sink.close();
    });

    test('writes only whole blocks when the source is shorter than declared',
        () async {
      final sink = CollectingSink();
      final data = List<int>.generate(150, (i) => i % 7);
      await expectLater(
        const HpaPacker(maxBlockLength: 100).pack(
          [MemoryFileSource('a.bin', data, length: 250, chunkSize: 50)],
          sink,
        ),
        sizeMismatch,
      );
      expect(sink.bytes, expectedPrefix('a.bin', 250, data.sublist(0, 100)));
      await sink.close();
    });
  });

  group('progress reporting', () {
    void expectMonotonic(List<ArchiveProgress> reports, int total) {
      expect(reports, isNotEmpty);
      var previous = 0;
      for (final report in reports) {
        expect(report.bytesProcessed, greaterThanOrEqualTo(previous));
        expect(report.bytesTotal, total);
        previous = report.bytesProcessed;
      }
      expect(reports.last.bytesProcessed, total);
      expect(reports.last.entriesCompleted, reports.last.entriesTotal);
    }

    final sources = <PackSource>[
      MemoryFileSource('a.bin', List.filled(250, 1)),
      const DirectorySource('d'),
      MemoryFileSource('empty.txt', const []),
      MemoryFileSource('b.bin', List.generate(130, (i) => i)),
    ];

    test('packer reports once per block and entry with rising byte counts',
        () async {
      final reports = <ArchiveProgress>[];
      final sink = CollectingSink();
      await const HpaPacker(maxBlockLength: 100)
          .pack(sources, sink, onProgress: reports.add);
      await sink.close();
      expectMonotonic(reports, 380);
      final blockReports = reports.where((r) => r.currentPath == 'a.bin');
      expect(blockReports.map((r) => r.bytesProcessed).toSet(),
          containsAll([100, 200, 250]));
    });

    test('unpacker reports once per block and entry with rising byte counts',
        () async {
      final sink = CollectingSink();
      await const HpaPacker(maxBlockLength: 100).pack(sources, sink);
      final bytes = sink.bytes;
      await sink.close();
      final reports = <ArchiveProgress>[];
      final target = MemoryEntryTarget();
      await const HpaUnpacker(maxBlockLength: 100)
          .unpack(Stream.value(bytes), target, onProgress: reports.add);
      await target.dispose();
      expectMonotonic(reports, 380);
      final blockReports = reports.where((r) => r.currentPath == 'a.bin');
      expect(blockReports.map((r) => r.bytesProcessed).toSet(),
          containsAll([100, 200, 250]));
    });
  });

  group('empty files', () {
    test('are written as a terminator and a zero crc32 right after the entry',
        () async {
      final bytes = await packToBytes([MemoryFileSource('e.txt', const [])]);
      final entryEnd = ArchiveLayout.headerSize + _entryStartSize('e.txt');
      expect(bytes.length, entryEnd + 4 + 4 + 1);
      expect(bytes.sublist(entryEnd, entryEnd + 4), [0, 0, 0, 0]);
      expect(bytes.sublist(entryEnd + 4, entryEnd + 8), [0, 0, 0, 0]);
      expect(bytes.last, ArchiveLayout.endMarker);
    });
  });
}
