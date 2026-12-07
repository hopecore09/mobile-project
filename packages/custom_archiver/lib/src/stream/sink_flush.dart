import 'dart:async';
import 'dart:io';

abstract final class SinkFlush {
  static Future<void> flush(StreamSink<List<int>> sink) {
    return sink is IOSink ? sink.flush() : Future<void>.value();
  }
}
