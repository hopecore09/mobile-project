import 'dart:typed_data';

import '../../api/archiver_error.dart';
import '../../api/archiver_exception.dart';
import '../../format/crc32.dart';
import '../bit/bit_reader.dart';
import '../huffman/huffman_alphabets.dart';
import '../huffman/huffman_table_codec.dart';
import '../lz77/lz77_block_writer.dart';
import 'block_frame.dart';

class DecodedBlock {
  final Uint8List bytes;
  final int bytesRead;
  final int method;

  const DecodedBlock({
    required this.bytes,
    required this.bytesRead,
    required this.method,
  });
}

class BlockDecoder {
  final int maxBlockLength;

  const BlockDecoder({required this.maxBlockLength});

  DecodedBlock decode(Uint8List data, {int offset = 0}) {
    final frame = BlockFrame.read(data, offset: offset);
    if (frame.originalLength < 1 || frame.originalLength > maxBlockLength) {
      throw ArchiverException(
        ArchiverError.invalidFormat,
        'Block originalLength ${frame.originalLength} is out of range',
      );
    }
    final restored = switch (frame.method) {
      BlockFrame.stored => _decodeStored(frame),
      BlockFrame.compressed => _decodeCompressed(frame),
      _ => throw ArchiverException(
          ArchiverError.invalidFormat,
          'Unknown block method ${frame.method}',
        ),
    };
    if (restored.length != frame.originalLength) {
      throw ArchiverException(
        ArchiverError.sizeMismatch,
        'Decoded ${restored.length} bytes, expected ${frame.originalLength}',
      );
    }
    if (Crc32.of(restored) != frame.crc) {
      throw const ArchiverException(
        ArchiverError.crcMismatch,
        'Block CRC-32 does not match the restored data',
      );
    }
    return DecodedBlock(
      bytes: restored,
      bytesRead: frame.bytesRead,
      method: frame.method,
    );
  }

  Uint8List _decodeStored(ParsedBlock frame) {
    if (frame.storedLength != frame.originalLength) {
      throw const ArchiverException(
        ArchiverError.invalidFormat,
        'Stored block length does not match originalLength',
      );
    }
    return Uint8List.fromList(frame.payload);
  }

  Uint8List _decodeCompressed(ParsedBlock frame) {
    var offset = 0;
    final litLen =
        HuffmanTableCodec.decodeLitLen(frame.payload, offset: offset);
    offset += litLen.bytesRead;
    final dist = HuffmanTableCodec.decodeDist(frame.payload, offset: offset);
    offset += dist.bytesRead;
    final bits = BitReader(Uint8List.sublistView(frame.payload, offset));
    final writer = Lz77BlockWriter(maxBlockLength: maxBlockLength);
    while (true) {
      final symbol = litLen.table.decode(bits);
      if (symbol == LitLenAlphabet.endOfBlock) {
        bits.checkZeroPadding();
        break;
      }
      if (symbol <= 255) {
        writer.writeLiteral(symbol);
        continue;
      }
      final length = LitLenAlphabet.lengthOf(symbol);
      final distCode = dist.table.decode(bits);
      final extraBits = DistAlphabet.extraBitCount(distCode);
      final extra = extraBits == 0 ? 0 : bits.readBits(extraBits);
      writer.copyMatch(length, DistAlphabet.decodeOffset(distCode, extra));
    }
    return writer.takeBytes();
  }
}
