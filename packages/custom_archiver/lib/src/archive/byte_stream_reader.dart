import 'dart:async';
import 'dart:typed_data';

import '../api/archiver_error.dart';
import '../api/archiver_exception.dart';
import 'archive_layout.dart';

class ByteStreamReader {
  final StreamIterator<List<int>> _chunks;
  List<int> _chunk = const [];
  var _index = 0;
  var _ended = false;
  final List<int> _unread = [];

  ByteStreamReader(Stream<List<int>> input) : _chunks = StreamIterator(input);

  Future<int> readByte() async {
    if (_unread.isNotEmpty) return _unread.removeAt(0);
    while (_index >= _chunk.length) {
      if (_ended || !await _chunks.moveNext()) {
        _ended = true;
        throw const ArchiverException(
          ArchiverError.truncatedData,
          'Archive ended before all bytes were read',
        );
      }
      _chunk = _chunks.current;
      _index = 0;
    }
    return _chunk[_index++];
  }

  Future<Uint8List> readExactly(int length) async {
    final bytes = Uint8List(length);
    for (var i = 0; i < length; i++) {
      bytes[i] = await readByte();
    }
    return bytes;
  }

  Future<int> readUint16() async {
    final bytes = await readExactly(2);
    return ArchiveLayout.readUint16(bytes, 0);
  }

  Future<int> readUint32() async {
    final bytes = await readExactly(4);
    return ArchiveLayout.readUint32(bytes, 0);
  }

  Future<int> readUint64() async {
    final bytes = await readExactly(8);
    return ArchiveLayout.readUint64(bytes, 0);
  }

  Future<int> peekUint32() async {
    final bytes = await readExactly(4);
    _unread.addAll(bytes);
    return ArchiveLayout.readUint32(bytes, 0);
  }

  Future<bool> get hasMore async {
    if (_unread.isNotEmpty) return true;
    while (true) {
      if (_index < _chunk.length) return true;
      if (_ended) return false;
      if (!await _chunks.moveNext()) {
        _ended = true;
        return false;
      }
      _chunk = _chunks.current;
      _index = 0;
    }
  }

  Future<void> close() => _chunks.cancel();
}
