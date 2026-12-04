import 'dart:typed_data';

import '../../format/crc32.dart';
import '../bit/bit_writer.dart';
import '../huffman/canonical_huffman.dart';
import '../huffman/huffman_table_codec.dart';
import '../lz77/lz77_encoder.dart';
import 'block_frame.dart';
import 'block_method.dart';
import 'block_symbol_counts.dart';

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
      method: useCompressed ? BlockMethod.compressed : BlockMethod.stored,
      crc: crc,
      payload: useCompressed ? compressed : original,
    );
  }

  Uint8List _compress(Uint8List original) {
    final tokens = Lz77Encoder(maxBlockLength: maxBlockLength).encode(original);
    final counts = BlockSymbolCounts.fromTokens(tokens);
    final litLen = CanonicalHuffman.fromFrequencies(counts.litLen);
    final dist = CanonicalHuffman.fromFrequencies(
      counts.dist,
      allowEmpty: true,
    );
    final bits = BitWriter();
    counts.writeTo(bits, litLen: litLen, dist: dist);
    final tables = BytesBuilder(copy: false)
      ..add(HuffmanTableCodec.encodeLitLen(litLen.lengths))
      ..add(HuffmanTableCodec.encodeDist(dist.lengths))
      ..add(bits.takeBytes());
    return tables.takeBytes();
  }
}
