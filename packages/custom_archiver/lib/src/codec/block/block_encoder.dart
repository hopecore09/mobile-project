import 'dart:typed_data';

import '../huffman/canonical_huffman.dart';
import '../huffman/huffman_alphabets.dart';
import '../huffman/huffman_table_codec.dart';
import '../lz77/lz77_encoder.dart';
import '../lz77/lz77_token.dart';
import '../../format/crc32.dart';
import '../bit/bit_writer.dart';
import 'block_frame.dart';

class BlockEncoder {
  final int maxBlockLength;

  const BlockEncoder({required this.maxBlockLength});

  Uint8List encode(Uint8List original) {
    if (original.isEmpty || original.length > maxBlockLength) {
      throw ArgumentError.value(
        original.length,
        'original',
        'must be in 1..$maxBlockLength',
      );
    }
    final crc = Crc32.of(original);
    final compressed = _compress(original);
    final useCompressed = compressed.length < original.length;
    return BlockFrame.write(
      originalLength: original.length,
      method: useCompressed ? BlockFrame.compressed : BlockFrame.stored,
      crc: crc,
      payload: useCompressed ? compressed : original,
    );
  }

  Uint8List _compress(Uint8List original) {
    final tokens = Lz77Encoder(maxBlockLength: maxBlockLength).encode(original);
    final litFreq = List<int>.filled(LitLenAlphabet.size, 0);
    final distFreq = List<int>.filled(DistAlphabet.size, 0);
    litFreq[LitLenAlphabet.endOfBlock] = 1;
    for (final token in tokens) {
      switch (token) {
        case Lz77Literal(:final byte):
          litFreq[byte]++;
        case Lz77Match(:final length, :final offset):
          litFreq[LitLenAlphabet.symbolForLength(length)]++;
          distFreq[DistAlphabet.encodeOffset(offset).$1]++;
      }
    }
    final litLen = CanonicalHuffman.fromFrequencies(litFreq);
    final dist = CanonicalHuffman.fromFrequencies(distFreq, allowEmpty: true);
    final bits = BitWriter();
    for (final token in tokens) {
      switch (token) {
        case Lz77Literal(:final byte):
          litLen.encode(bits, byte);
        case Lz77Match(:final length, :final offset):
          litLen.encode(bits, LitLenAlphabet.symbolForLength(length));
          final (code, extra) = DistAlphabet.encodeOffset(offset);
          dist.encode(bits, code);
          final extraBits = DistAlphabet.extraBitCount(code);
          if (extraBits > 0) bits.writeBits(extra, extraBits);
      }
    }
    litLen.encode(bits, LitLenAlphabet.endOfBlock);
    final tables = BytesBuilder(copy: false)
      ..add(HuffmanTableCodec.encodeLitLen(litLen.lengths))
      ..add(HuffmanTableCodec.encodeDist(dist.lengths))
      ..add(bits.takeBytes());
    return tables.takeBytes();
  }
}
