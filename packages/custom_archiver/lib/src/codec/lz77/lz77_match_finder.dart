import 'dart:math';
import 'dart:typed_data';

import 'lz77_limits.dart';
import 'lz77_token.dart';

class Lz77MatchFinder {
  static const int _hashBits = 15;
  static const int _hashMask = (1 << _hashBits) - 1;
  static const int _noPosition = -1;

  final Uint8List _data;
  final int maxChainLength;
  final Int32List _head = Int32List(1 << _hashBits)
    ..fillRange(0, 1 << _hashBits, _noPosition);
  final Int32List _previous;

  Lz77MatchFinder(this._data, {this.maxChainLength = 128})
      : _previous = Int32List(_data.length);

  void insert(int position) {
    if (position + Lz77Limits.minMatchLength > _data.length) return;
    final hash = _hashAt(position);
    _previous[position] = _head[hash];
    _head[hash] = position;
  }

  Lz77Match? findLongest(int position) {
    final limit = min(Lz77Limits.maxMatchLength, _data.length - position);
    if (limit < Lz77Limits.minMatchLength) return null;
    var bestLength = 0;
    var bestOffset = 0;
    var candidate = _head[_hashAt(position)];
    var steps = 0;
    while (candidate != _noPosition &&
        position - candidate <= Lz77Limits.maxOffset &&
        steps < maxChainLength) {
      final length = _commonLength(candidate, position, limit);
      if (length > bestLength) {
        bestLength = length;
        bestOffset = position - candidate;
        if (length == limit) break;
      }
      candidate = _previous[candidate];
      steps++;
    }
    if (bestLength < Lz77Limits.minMatchLength) return null;
    return Lz77Match(bestLength, bestOffset);
  }

  int _commonLength(int candidate, int position, int limit) {
    var length = 0;
    while (length < limit &&
        _data[candidate + length] == _data[position + length]) {
      length++;
    }
    return length;
  }

  int _hashAt(int position) {
    final value = (_data[position] << 16) |
        (_data[position + 1] << 8) |
        _data[position + 2];
    return ((value * 0x9E3779B1) >> (32 - _hashBits)) & _hashMask;
  }
}
