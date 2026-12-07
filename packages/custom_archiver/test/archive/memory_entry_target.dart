import 'dart:async';
import 'dart:typed_data';

import 'package:custom_archiver/custom_archiver.dart';

import 'collecting_sink.dart';

class MemoryEntryTarget implements EntryTarget {
  final Map<String, Uint8List> files = {};
  final List<String> directories = [];
  var createCount = 0;
  var createDirectoryCount = 0;
  var abortCount = 0;
  Error? abortError;
  Error? createError;
  StreamSink<List<int>> Function()? sinkFactory;
  final Map<String, CollectingSink> _sinks = {};
  final Map<String, CollectingSink> _open = {};

  CollectingSink? sinkFor(String path) => _sinks[path];

  @override
  Future<StreamSink<List<int>>> create(EntryHeader header) async {
    createCount++;
    final failure = createError;
    if (failure != null) throw failure;
    final factory = sinkFactory;
    if (factory != null) return factory();
    final sink = CollectingSink();
    _sinks[header.path] = sink;
    _open[header.path] = sink;
    return sink;
  }

  @override
  Future<void> createDirectory(EntryHeader header) async {
    createDirectoryCount++;
    directories.add(header.path);
  }

  @override
  Future<void> abort(EntryHeader header) async {
    abortCount++;
    final sink = _open.remove(header.path);
    if (sink != null) {
      try {
        await sink.close();
      } on Object catch (_) {}
    }
    files.remove(header.path);
    final error = abortError;
    if (error != null) throw error;
  }

  void takeClosedFiles() {
    for (final entry in _open.entries) {
      files[entry.key] = entry.value.bytes;
    }
  }

  Future<void> dispose() async {
    takeClosedFiles();
    for (final sink in _open.values) {
      await sink.close();
    }
    _open.clear();
  }
}
