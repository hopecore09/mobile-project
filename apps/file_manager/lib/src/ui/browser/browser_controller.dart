import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../../data/file_listing_exception.dart';
import '../../data/file_system_repository.dart';
import '../../domain/file_entry.dart';
import 'browser_state.dart';

class BrowserController extends ChangeNotifier {
  final FileSystemRepository repository;
  final String rootPath;
  String _currentPath;
  BrowserState _state = const BrowserLoading();
  var _request = 0;
  var _disposed = false;

  BrowserController({required this.repository, required this.rootPath})
    : _currentPath = rootPath;

  String get currentPath => _currentPath;

  BrowserState get state => _state;

  bool get canGoUp => p.isWithin(rootPath, _currentPath);

  Future<void> open(String path) async {
    final request = ++_request;
    _currentPath = path;
    _update(const BrowserLoading());
    try {
      final entries = await repository.list(path);
      if (request == _request) _update(BrowserLoaded(entries));
    } on FileListingException catch (error) {
      if (request == _request) {
        _update(BrowserFailed('Cannot open this folder: ${error.message}'));
      }
    }
  }

  Future<void> enter(FileEntry entry) async {
    if (entry.isDirectory) await open(entry.path);
  }

  Future<bool> goUp() async {
    if (!canGoUp) return false;
    await open(p.dirname(_currentPath));
    return true;
  }

  Future<void> refresh() => open(_currentPath);

  void _update(BrowserState state) {
    if (_disposed) return;
    _state = state;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
