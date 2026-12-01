import 'dart:typed_data';

import 'lz77_limits.dart';
import 'lz77_match_finder.dart';
import 'lz77_token.dart';

class Lz77Encoder {
  final int maxChainLength;
  final int lazyMatchThreshold;

  const Lz77Encoder({this.maxChainLength = 128, this.lazyMatchThreshold = 32});

  List<Lz77Token> encode(Uint8List block) {
    if (block.length > Lz77Limits.maxBlockLength) {
      throw ArgumentError.value(
        block.length,
        'block',
        'must not exceed ${Lz77Limits.maxBlockLength} bytes',
      );
    }
    final finder = Lz77MatchFinder(block, maxChainLength: maxChainLength);
    final tokens = <Lz77Token>[];
    var position = 0;
    while (position < block.length) {
      var match = finder.findLongest(position);
      finder.insert(position);
      if (match == null) {
        tokens.add(Lz77Literal(block[position]));
        position++;
        continue;
      }
      while (
          match!.length < lazyMatchThreshold && position + 1 < block.length) {
        final next = finder.findLongest(position + 1);
        if (next == null || next.length <= match.length) break;
        tokens.add(Lz77Literal(block[position]));
        position++;
        finder.insert(position);
        match = next;
      }
      tokens.add(match);
      for (var i = position + 1; i < position + match.length; i++) {
        finder.insert(i);
      }
      position += match.length;
    }
    return tokens;
  }
}
