import 'dart:typed_data';

import 'lz77_match_finder.dart';
import 'lz77_token.dart';

class Lz77Encoder {
  final int maxBlockLength;
  final int maxChainLength;
  final int lazyMatchThreshold;

  const Lz77Encoder({
    required this.maxBlockLength,
    this.maxChainLength = 128,
    this.lazyMatchThreshold = 32,
  });

  List<Lz77Token> encode(Uint8List block) {
    if (block.length > maxBlockLength) {
      throw ArgumentError.value(
        block.length,
        'block',
        'must not exceed $maxBlockLength bytes',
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
      final deferred = _deferToLongerMatches(finder, block, position, match);
      match = deferred.match;
      position = deferred.position;
      tokens.addAll(deferred.literals);
      tokens.add(match);
      for (var i = position + 1; i < position + match.length; i++) {
        finder.insert(i);
      }
      position += match.length;
    }
    return tokens;
  }

  ({List<Lz77Literal> literals, int position, Lz77Match match})
      _deferToLongerMatches(
    Lz77MatchFinder finder,
    Uint8List block,
    int position,
    Lz77Match match,
  ) {
    final literals = <Lz77Literal>[];
    while (match.length < lazyMatchThreshold && position + 1 < block.length) {
      final next = finder.findLongest(position + 1);
      if (next == null || next.length <= match.length) break;
      literals.add(Lz77Literal(block[position]));
      position++;
      finder.insert(position);
      match = next;
    }
    return (literals: literals, position: position, match: match);
  }
}
