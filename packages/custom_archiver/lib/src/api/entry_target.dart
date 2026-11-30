import 'dart:async';

import 'entry_header.dart';

abstract interface class EntryTarget {
  Future<StreamSink<List<int>>> create(EntryHeader header);

  Future<void> createDirectory(EntryHeader header);

  Future<void> abort(EntryHeader header);
}
