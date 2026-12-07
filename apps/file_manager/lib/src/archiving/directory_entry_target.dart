import 'dart:async';
import 'dart:io';

import 'package:custom_archiver/custom_archiver.dart';
import 'package:path/path.dart' as p;

class DirectoryEntryTarget implements EntryTarget {
  final String root;
  final Map<String, IOSink> _open = {};

  DirectoryEntryTarget(this.root);

  @override
  Future<StreamSink<List<int>>> create(EntryHeader header) async {
    final file = File(_resolve(header.path));
    await file.parent.create(recursive: true);
    final sink = file.openWrite();
    _open[header.path] = sink;
    unawaited(
      sink.done.then((_) => _open.remove(header.path), onError: (_) {}),
    );
    return sink;
  }

  @override
  Future<void> createDirectory(EntryHeader header) async {
    await Directory(_resolve(header.path)).create(recursive: true);
  }

  @override
  Future<void> abort(EntryHeader header) async {
    final sink = _open.remove(header.path);
    if (sink != null) {
      try {
        await sink.close();
      } on FileSystemException catch (_) {}
    }
    final file = File(_resolve(header.path));
    if (await file.exists()) await file.delete();
  }

  String _resolve(String archivePath) {
    final resolved = p.joinAll([root, ...p.posix.split(archivePath)]);
    if (!p.isWithin(root, resolved)) {
      throw ArchiverException(
        ArchiverError.unsafePath,
        'Entry $archivePath points outside the destination',
      );
    }
    return resolved;
  }
}
