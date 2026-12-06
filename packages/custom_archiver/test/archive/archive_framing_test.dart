import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:custom_archiver/custom_archiver.dart';
import 'package:custom_archiver/src/archive/archive_header.dart';
import 'package:custom_archiver/src/archive/archive_layout.dart';
import 'package:custom_archiver/src/archive/archive_writer.dart';
import 'package:custom_archiver/src/archive/byte_stream_reader.dart';
import 'package:test/test.dart';

import 'collecting_sink.dart';

final _invalidMagic = throwsA(
  isA<ArchiverException>().having(
    (e) => e.code,
    'code',
    ArchiverError.invalidMagic,
  ),
);

final _unsupportedVersion = throwsA(
  isA<ArchiverException>().having(
    (e) => e.code,
    'code',
    ArchiverError.unsupportedVersion,
  ),
);

final _invalidFormat = throwsA(
  isA<ArchiverException>().having(
    (e) => e.code,
    'code',
    ArchiverError.invalidFormat,
  ),
);

final _truncated = throwsA(
  isA<ArchiverException>().having(
    (e) => e.code,
    'code',
    ArchiverError.truncatedData,
  ),
);

void main() {
  group('ArchiveWriter and ArchiveHeader', () {
    test('writes a header that parse can read', () async {
      final sink = CollectingSink();
      ArchiveWriter(sink)
        ..writeHeader(entryCount: 3, totalOriginalSize: 0x100000002)
        ..writeEnd();
      final bytes = sink.bytes;
      await sink.close();
      expect(bytes.sublist(0, 4), ArchiveLayout.magic);
      expect(bytes[4], 1);
      final header =
          ArchiveHeader.parse(bytes.sublist(0, ArchiveLayout.headerSize));
      expect(header.entryCount, 3);
      expect(header.totalOriginalSize, 0x100000002);
      expect(bytes.last, ArchiveLayout.endMarker);
    });

    test('writes a directory entry and a file entry prefix', () async {
      final sink = CollectingSink();
      ArchiveWriter(sink)
        ..writeHeader(entryCount: 2, totalOriginalSize: 4)
        ..writeEntryStart(
          path: 'docs/empty',
          type: EntryType.directory,
          originalSize: 0,
        )
        ..writeEntryStart(
          path: 'docs/a.txt',
          type: EntryType.file,
          originalSize: 4,
        )
        ..writeTerminator()
        ..writeFileCrc(0)
        ..writeEnd();
      final bytes = sink.bytes;
      await sink.close();
      expect(bytes[ArchiveLayout.headerSize], ArchiveLayout.entryMarker);
      final path = utf8.encode('docs/empty');
      expect(
        ArchiveLayout.readUint16(bytes, ArchiveLayout.headerSize + 1),
        path.length,
      );
    });

    test('rejects a bad magic and an unsupported version', () {
      final header = Uint8List(ArchiveLayout.headerSize);
      expect(() => ArchiveHeader.parse(header), _invalidMagic);
      header.setAll(0, ArchiveLayout.magic);
      header[ArchiveLayout.versionOffset] = 2;
      expect(() => ArchiveHeader.parse(header), _unsupportedVersion);
    });
  });

  group('ArchiveLayout.readUint64', () {
    test('reads the largest supported value', () {
      final bytes = ArchiveLayout.uint64(0x7FFFFFFFFFFFFFFF);
      expect(ArchiveLayout.readUint64(bytes, 0), 0x7FFFFFFFFFFFFFFF);
    });

    test('rejects values with the top bit set', () {
      final bytes = Uint8List(8)..[7] = 0x80;
      expect(() => ArchiveLayout.readUint64(bytes, 0), _invalidFormat);
      final all = Uint8List.fromList(List.filled(8, 0xFF));
      expect(() => ArchiveLayout.readUint64(all, 0), _invalidFormat);
    });

    test('rejects a negative totalOriginalSize in the archive header', () {
      final header = Uint8List(ArchiveLayout.headerSize)
        ..setAll(0, ArchiveLayout.magic);
      header[ArchiveLayout.versionOffset] = ArchiveLayout.version;
      header[ArchiveLayout.totalOriginalSizeOffset + 7] = 0x80;
      expect(() => ArchiveHeader.parse(header), _invalidFormat);
    });
  });

  group('ByteStreamReader', () {
    test('reads integers across chunk boundaries', () async {
      final sink = CollectingSink();
      ArchiveWriter(sink)
        ..writeHeader(entryCount: 1, totalOriginalSize: 0)
        ..writeEntryStart(
          path: 'empty.txt',
          type: EntryType.file,
          originalSize: 0,
        )
        ..writeTerminator()
        ..writeFileCrc(0)
        ..writeEnd();
      final bytes = sink.bytes;
      await sink.close();
      final chunks = [
        for (var i = 0; i < bytes.length; i++) [bytes[i]],
      ];
      final reader = ByteStreamReader(Stream.fromIterable(chunks));
      final header = ArchiveHeader.parse(
        await reader.readExactly(ArchiveLayout.headerSize),
      );
      expect(header.entryCount, 1);
      expect(await reader.readByte(), ArchiveLayout.entryMarker);
      final pathLength = await reader.readUint16();
      expect(utf8.decode(await reader.readExactly(pathLength)), 'empty.txt');
      expect(await reader.readByte(), EntryType.file.code);
      expect(await reader.readUint64(), 0);
      expect(await reader.peekUint32(), 0);
      expect(await reader.readUint32(), 0);
      expect(await reader.readUint32(), 0);
      expect(await reader.readByte(), ArchiveLayout.endMarker);
      expect(await reader.hasMore, isFalse);
      await reader.close();
    });

    test('rejects a negative uint64', () async {
      final bytes = Uint8List(8)..[7] = 0x80;
      final reader = ByteStreamReader(Stream.value(bytes));
      await expectLater(reader.readUint64(), _invalidFormat);
      await reader.close();
    });

    test('reads a range spanning several chunks and empty chunks', () async {
      final reader = ByteStreamReader(
        Stream.fromIterable([
          [1, 2, 3],
          <int>[],
          [4],
          [5, 6, 7, 8, 9],
        ]),
      );
      expect(await reader.readByte(), 1);
      expect(await reader.readExactly(6), [2, 3, 4, 5, 6, 7]);
      expect(await reader.readExactly(2), [8, 9]);
      expect(await reader.hasMore, isFalse);
      await reader.close();
    });

    test('reads a large range spread over many chunks', () async {
      final data = Uint8List.fromList(
        List<int>.generate(300000, (i) => (i * 31) & 0xFF),
      );
      final chunks = [
        for (var i = 0; i < data.length; i += 4096)
          data.sublist(i, i + 4096 > data.length ? data.length : i + 4096),
      ];
      final reader = ByteStreamReader(Stream.fromIterable(chunks));
      expect(await reader.readExactly(data.length), data);
      expect(await reader.hasMore, isFalse);
      await reader.close();
    });

    test('peeks a uint32 across chunks without consuming it', () async {
      final reader = ByteStreamReader(
        Stream.fromIterable([
          [9],
          [0x78, 0x56],
          <int>[],
          [0x34, 0x12],
          [7],
        ]),
      );
      expect(await reader.readByte(), 9);
      expect(await reader.peekUint32(), 0x12345678);
      expect(await reader.peekUint32(), 0x12345678);
      expect(await reader.readUint32(), 0x12345678);
      expect(await reader.readByte(), 7);
      expect(await reader.hasMore, isFalse);
      await reader.close();
    });

    test('peeks inside a single chunk and keeps the rest readable', () async {
      final reader = ByteStreamReader(
        Stream.value([1, 0, 0, 0, 2, 0, 0, 0]),
      );
      expect(await reader.peekUint32(), 1);
      expect(await reader.readUint32(), 1);
      expect(await reader.readUint32(), 2);
      await reader.close();
    });

    test('throws when peeking past the end', () async {
      final reader = ByteStreamReader(
        Stream.fromIterable([
          [1],
          [2],
        ]),
      );
      await expectLater(reader.peekUint32(), _truncated);
      await reader.close();
    });

    test('throws when the stream is truncated', () async {
      final reader = ByteStreamReader(
        Stream.fromIterable([
          [1, 2],
        ]),
      );
      expect(reader.readExactly(4), _truncated);
      await reader.close();
    });
  });
}
