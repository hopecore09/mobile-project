import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

class FlushCountingIoSink implements IOSink {
  final BytesBuilder _bytes = BytesBuilder(copy: false);
  final Completer<void> _done = Completer<void>();
  var flushCount = 0;

  Uint8List get bytes => _bytes.toBytes();

  @override
  void add(List<int> data) {
    _bytes.add(data);
  }

  @override
  Future<void> flush() async {
    flushCount++;
  }

  @override
  Future<void> close() {
    if (!_done.isCompleted) _done.complete();
    return _done.future;
  }

  @override
  Future<void> get done => _done.future;

  @override
  void addError(Object error, [StackTrace? stackTrace]) {
    if (!_done.isCompleted) _done.completeError(error, stackTrace);
  }

  @override
  Future<void> addStream(Stream<List<int>> stream) => stream.forEach(add);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName} is not supported');
}
