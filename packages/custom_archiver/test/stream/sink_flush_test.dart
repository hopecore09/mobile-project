import 'package:custom_archiver/src/stream/sink_flush.dart';
import 'package:test/test.dart';

import '../archive/collecting_sink.dart';
import '../archive/flush_counting_io_sink.dart';

void main() {
  group('SinkFlush', () {
    test('flushes an IOSink', () async {
      final sink = FlushCountingIoSink();
      await SinkFlush.flush(sink);
      await SinkFlush.flush(sink);
      expect(sink.flushCount, 2);
      await sink.close();
    });

    test('does nothing for a sink that is not an IOSink', () async {
      final sink = CollectingSink();
      await SinkFlush.flush(sink);
      await sink.close();
    });
  });
}
