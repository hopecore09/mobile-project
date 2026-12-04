import '../huffman/canonical_huffman.dart';
import '../huffman/huffman_alphabets.dart';
import '../lz77/lz77_token.dart';
import '../bit/bit_writer.dart';

class BlockSymbolCounts {
  final List<int> litLen;
  final List<int> dist;
  final List<_CodedToken> _tokens;

  BlockSymbolCounts._(this.litLen, this.dist, this._tokens);

  factory BlockSymbolCounts.fromTokens(List<Lz77Token> tokens) {
    final litLen = List<int>.filled(LitLenAlphabet.size, 0);
    final dist = List<int>.filled(DistAlphabet.size, 0);
    final coded = <_CodedToken>[
      for (final token in tokens) _CodedToken.fromLz77(token, litLen, dist),
    ];
    litLen[LitLenAlphabet.endOfBlock]++;
    return BlockSymbolCounts._(litLen, dist, coded);
  }

  void writeTo(
    BitWriter bits, {
    required CanonicalHuffman litLen,
    required CanonicalHuffman dist,
  }) {
    for (final token in _tokens) {
      token.writeTo(bits, litLen: litLen, dist: dist);
    }
    litLen.encode(bits, LitLenAlphabet.endOfBlock);
  }
}

sealed class _CodedToken {
  const _CodedToken();

  factory _CodedToken.fromLz77(
    Lz77Token token,
    List<int> litLen,
    List<int> dist,
  ) {
    switch (token) {
      case Lz77Literal(:final byte):
        litLen[byte]++;
        return _CodedLiteral(byte);
      case Lz77Match(:final length, :final offset):
        final lengthSymbol = LitLenAlphabet.symbolForLength(length);
        final (code, extra) = DistAlphabet.encodeOffset(offset);
        final extraBits = DistAlphabet.extraBitCount(code);
        litLen[lengthSymbol]++;
        dist[code]++;
        return _CodedMatch(lengthSymbol, code, extra, extraBits);
    }
  }

  void writeTo(
    BitWriter bits, {
    required CanonicalHuffman litLen,
    required CanonicalHuffman dist,
  });
}

final class _CodedLiteral extends _CodedToken {
  final int byte;

  const _CodedLiteral(this.byte);

  @override
  void writeTo(
    BitWriter bits, {
    required CanonicalHuffman litLen,
    required CanonicalHuffman dist,
  }) {
    litLen.encode(bits, byte);
  }
}

final class _CodedMatch extends _CodedToken {
  final int lengthSymbol;
  final int distCode;
  final int extra;
  final int extraBits;

  const _CodedMatch(
      this.lengthSymbol, this.distCode, this.extra, this.extraBits);

  @override
  void writeTo(
    BitWriter bits, {
    required CanonicalHuffman litLen,
    required CanonicalHuffman dist,
  }) {
    litLen.encode(bits, lengthSymbol);
    dist.encode(bits, distCode);
    if (extraBits > 0) bits.writeBits(extra, extraBits);
  }
}
