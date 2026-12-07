import 'dart:async';
import 'dart:typed_data';

class CollectingSink implements StreamSink<List<int>> {
  final BytesBuilder _bytes = BytesBuilder(copy: false);
  final Completer<void> _done = Completer<void>();

  Uint8List get bytes => _bytes.toBytes();

  bool get isClosed => _done.isCompleted;

  @override
  void add(List<int> event) => _bytes.add(event);

  @override
  void addError(Object error, [StackTrace? stackTrace]) {
    if (!_done.isCompleted) {
      _done.completeError(error, stackTrace);
    }
  }

  @override
  Future<void> addStream(Stream<List<int>> stream) => stream.forEach(add);

  @override
  Future<void> close() {
    if (!_done.isCompleted) _done.complete();
    return done;
  }

  @override
  Future<void> get done => _done.future;
}
