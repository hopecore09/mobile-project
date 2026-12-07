import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../../data/file_operation_exception.dart';
import '../../data/file_operations.dart';
import '../../domain/file_entry.dart';
import '../browser/browser_controller.dart';
import 'file_clipboard.dart';

class FileActionsController extends ChangeNotifier {
  final FileOperations operations;
  final BrowserController browser;
  final Set<String> _selected = {};
  FileClipboard? _clipboard;
  var _busy = false;

  FileActionsController({required this.operations, required this.browser}) {
    browser.addListener(_dropStaleSelection);
  }

  Set<String> get selected => Set.unmodifiable(_selected);

  bool get hasSelection => _selected.isNotEmpty;

  bool isSelected(FileEntry entry) => _selected.contains(entry.path);

  FileClipboard? get clipboard => _clipboard;

  bool get busy => _busy;

  void toggle(FileEntry entry) {
    if (!_selected.remove(entry.path)) _selected.add(entry.path);
    notifyListeners();
  }

  void clearSelection() {
    if (_selected.isEmpty) return;
    _selected.clear();
    notifyListeners();
  }

  void copySelection() => _toClipboard(ClipboardMode.copy);

  void moveSelection() => _toClipboard(ClipboardMode.move);

  void cancelClipboard() {
    _clipboard = null;
    notifyListeners();
  }

  Future<String?> createFolder(String name) =>
      _run(() => operations.createDirectory(browser.currentPath, name));

  Future<String?> renameSelected(String newName) {
    final path = _selected.single;
    return _run(() async {
      await operations.rename(path, newName);
      _selected.clear();
    });
  }

  Future<String?> deleteSelected() {
    final paths = _selected.toList();
    return _run(() async {
      for (final path in paths) {
        await operations.delete(path);
        _selected.remove(path);
      }
    });
  }

  Future<String?> paste() {
    final clipboard = _clipboard;
    if (clipboard == null) return Future.value();
    final target = browser.currentPath;
    return _run(() async {
      for (final path in clipboard.paths) {
        switch (clipboard.mode) {
          case ClipboardMode.copy:
            await operations.copy(path, target);
          case ClipboardMode.move:
            await operations.move(path, target);
        }
      }
      _clipboard = null;
    });
  }

  String selectedName() => p.basename(_selected.single);

  void _toClipboard(ClipboardMode mode) {
    _clipboard = FileClipboard(_selected.toList(), mode);
    _selected.clear();
    notifyListeners();
  }

  Future<String?> _run(Future<void> Function() action) async {
    _busy = true;
    notifyListeners();
    String? error;
    try {
      await action();
    } on FileOperationException catch (failure) {
      error = failure.message;
    }
    _busy = false;
    notifyListeners();
    await browser.refresh();
    return error;
  }

  void _dropStaleSelection() {
    final current = browser.currentPath;
    final before = _selected.length;
    _selected.removeWhere((path) => !p.equals(p.dirname(path), current));
    if (_selected.length != before) notifyListeners();
  }

  @override
  void dispose() {
    browser.removeListener(_dropStaleSelection);
    super.dispose();
  }
}
