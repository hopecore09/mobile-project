import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import '../api/archiver_error.dart';
import '../api/archiver_exception.dart';
import 'archive_layout.dart';

class ByteStreamReader {
  final StreamIterator<List<int>> _chunks;
  List<int> _chunk = const [];
  var _index = 0;
  var _ended = false;

  ByteStreamReader(Stream<List<int>> input) : _chunks = StreamIterator(input);

  int get _available => _chunk.length - _index;

  Future<int> readByte() async {
    if (_available == 0) await _advance();
    return _chunk[_index++];
  }

  Future<Uint8List> readExactly(int length) async {
    final bytes = Uint8List(length);
    var filled = 0;
    while (filled < length) {
      if (_available == 0) await _advance();
      final count = min(length - filled, _available);
      bytes.setRange(filled, filled + count, _chunk, _index);
      filled += count;
      _index += count;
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
    if (_available < 4) await _gather(4);
    return ArchiveLayout.readUint32(_chunk, _index);
  }

  Future<bool> get hasMore async {
    while (_available == 0) {
      if (!await _moveNext()) return false;
    }
    return true;
  }

  Future<void> close() => _chunks.cancel();

  Future<void> _advance() async {
    while (_available == 0) {
      if (!await _moveNext()) {
        throw const ArchiverException(
          ArchiverError.truncatedData,
          'Archive ended before all bytes were read',
        );
      }
    }
  }

  Future<bool> _moveNext() async {
    if (_ended || !await _chunks.moveNext()) {
      _ended = true;
      return false;
    }
    _chunk = _chunks.current;
    _index = 0;
    return true;
  }

  Future<void> _gather(int count) async {
    final merged = BytesBuilder()..add(_chunk.sublist(_index));
    while (merged.length < count) {
      if (!await _moveNext()) {
        _chunk = merged.takeBytes();
        _index = 0;
        throw const ArchiverException(
          ArchiverError.truncatedData,
          'Archive ended before all bytes were read',
        );
      }
      merged.add(_chunk);
    }
    _chunk = merged.takeBytes();
    _index = 0;
  }
}
