import 'dart:async';
import 'dart:typed_data';

import 'package:custom_archiver/custom_archiver.dart';
import 'package:test/test.dart';

import 'flush_counting_io_sink.dart';
import 'memory_file_source.dart';

class _FlushCountingTarget implements EntryTarget {
  final FlushCountingIoSink fileSink = FlushCountingIoSink();
  var createCount = 0;

  @override
  Future<StreamSink<List<int>>> create(EntryHeader header) async {
    createCount++;
    return fileSink;
  }

  @override
  Future<void> createDirectory(EntryHeader header) async {}

  @override
  Future<void> abort(EntryHeader header) async {
    await fileSink.close();
  }
}

void main() {
  group('HpaUnpacker output flushing', () {
    test('flushes an IOSink once per block', () async {
      const blockLength = 1000;
      final data = Uint8List.fromList(
        List<int>.generate(blockLength * 3 + 10, (i) => (i * 13) & 0xFF),
      );
      final sink = FlushCountingIoSink();
      await const HpaPacker(maxBlockLength: blockLength)
          .pack([MemoryFileSource('a.bin', data)], sink);
      final bytes = sink.bytes;
      await sink.close();
      final target = _FlushCountingTarget();
      await const HpaUnpacker(maxBlockLength: blockLength)
          .unpack(Stream.value(bytes), target);
      expect(target.fileSink.flushCount, 4);
      expect(target.fileSink.bytes, data);
      await target.fileSink.close();
    });

    test('does not flush when a file has no data blocks', () async {
      final packed = FlushCountingIoSink();
      await const HpaPacker().pack(
        [MemoryFileSource('empty.txt', const [])],
        packed,
      );
      final bytes = packed.bytes;
      await packed.close();
      final target = _FlushCountingTarget();
      await const HpaUnpacker().unpack(Stream.value(bytes), target);
      expect(target.createCount, 1);
      expect(target.fileSink.flushCount, 0);
      await target.fileSink.close();
    });
  });
}
