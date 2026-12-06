import 'dart:typed_data';

import 'package:custom_archiver/custom_archiver.dart';
import 'package:test/test.dart';

import 'flush_counting_io_sink.dart';
import 'memory_entry_target.dart';
import 'memory_file_source.dart';

void main() {
  group('HpaPacker output flushing', () {
    test('flushes an IOSink once per block', () async {
      const blockLength = 1000;
      const packer = HpaPacker(maxBlockLength: blockLength);
      final sink = FlushCountingIoSink();
      final data = Uint8List.fromList(
        List<int>.generate(blockLength * 3 + 10, (i) => (i * 7) & 0xFF),
      );
      await packer.pack([MemoryFileSource('a.bin', data)], sink);
      expect(sink.flushCount, 4);
      await sink.close();
      final target = MemoryEntryTarget();
      await const HpaUnpacker(maxBlockLength: blockLength)
          .unpack(Stream.value(sink.bytes), target);
      await target.dispose();
      expect(target.files['a.bin'], data);
    });

    test('does not flush when no data blocks are written', () async {
      final sink = FlushCountingIoSink();
      await const HpaPacker().pack(
        [MemoryFileSource('empty.txt', const []), const DirectorySource('d')],
        sink,
      );
      expect(sink.flushCount, 0);
      await sink.close();
    });
  });
}
