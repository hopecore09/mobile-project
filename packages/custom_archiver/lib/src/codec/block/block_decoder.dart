import 'dart:typed_data';

import '../../api/archiver_error.dart';
import '../../api/archiver_exception.dart';
import '../../format/crc32.dart';
import '../bit/bit_reader.dart';
import '../huffman/huffman_alphabets.dart';
import '../huffman/huffman_table_codec.dart';
import '../lz77/lz77_block_writer.dart';
import 'block_frame.dart';
import 'block_method.dart';

class DecodedBlock {
  final Uint8List bytes;
  final int bytesRead;
  final BlockMethod method;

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
    final frame = BlockFrame.read(
      data,
      offset: offset,
      maxBlockLength: maxBlockLength,
    );
    final restored = decodePayload(frame, frame.payload);
    return DecodedBlock(
      bytes: frame.method == BlockMethod.stored
          ? Uint8List.fromList(restored)
          : restored,
      bytesRead: frame.bytesRead,
      method: frame.method,
    );
  }

  Uint8List decodePayload(BlockHeader header, Uint8List payload) {
    header.validate(maxBlockLength);
    if (payload.length != header.storedLength) {
      throw const ArchiverException(
        ArchiverError.invalidFormat,
        'Block payload does not match storedLength',
      );
    }
    final restored = switch (header.method) {
      BlockMethod.stored => payload,
      BlockMethod.compressed => _decodeCompressedPayload(header, payload),
    };
    if (restored.length != header.originalLength) {
      throw ArchiverException(
        ArchiverError.sizeMismatch,
        'Decoded ${restored.length} bytes, expected ${header.originalLength}',
      );
    }
    if (Crc32.of(restored) != header.crc) {
      throw const ArchiverException(
        ArchiverError.crcMismatch,
        'Block CRC-32 does not match the restored data',
      );
    }
    return restored;
  }

  Uint8List _decodeCompressedPayload(BlockHeader header, Uint8List payload) {
    try {
      return _decodeCompressed(header, payload);
    } on ArchiverException catch (error) {
      if (error.code != ArchiverError.truncatedData) rethrow;
      throw ArchiverException(
        ArchiverError.invalidFormat,
        'Compressed block data ends before its end-of-block symbol',
        cause: error,
      );
    }
  }

  Uint8List _decodeCompressed(BlockHeader header, Uint8List payload) {
    var offset = 0;
    final litLen = HuffmanTableCodec.decodeLitLen(payload, offset: offset);
    offset += litLen.bytesRead;
    final dist = HuffmanTableCodec.decodeDist(payload, offset: offset);
    offset += dist.bytesRead;
    final bits = BitReader(Uint8List.sublistView(payload, offset));
    final writer = Lz77BlockWriter(maxBlockLength: header.originalLength);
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
