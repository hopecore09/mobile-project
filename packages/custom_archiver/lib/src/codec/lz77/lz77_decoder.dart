import 'dart:typed_data';

import 'lz77_block_writer.dart';
import 'lz77_token.dart';

class Lz77Decoder {
  final int maxBlockLength;

  const Lz77Decoder({required this.maxBlockLength});

  Uint8List decode(Iterable<Lz77Token> tokens) {
    final writer = Lz77BlockWriter(maxBlockLength: maxBlockLength);
    for (final token in tokens) {
      switch (token) {
        case Lz77Literal(:final byte):
          writer.writeLiteral(byte);
        case Lz77Match(:final length, :final offset):
          writer.copyMatch(length, offset);
      }
    }
    return writer.takeBytes();
  }
}
