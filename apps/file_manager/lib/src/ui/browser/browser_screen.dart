import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../archiving/archive_error_messages.dart';
import '../../archiving/archive_names.dart';
import '../../archiving/archive_task.dart';
import '../../domain/file_entry.dart';

import '../actions/file_actions_controller.dart';
import '../dialogs/archive_progress_dialog.dart';
import '../dialogs/confirm_dialog.dart';
import '../dialogs/name_dialog.dart';
import 'browser_controller.dart';
import 'browser_state.dart';
import 'clipboard_bar.dart';
import 'entry_tile.dart';

class BrowserScreen extends StatefulWidget {
  final BrowserController controller;
  final FileActionsController actions;
  final ArchiveRunner archiveRunner;

  const BrowserScreen({
    super.key,
    required this.controller,
    required this.actions,
    required this.archiveRunner,
  });

  @override
  State<BrowserScreen> createState() => _BrowserScreenState();
}

class _BrowserScreenState extends State<BrowserScreen> {
  BrowserController get _browser => widget.controller;

  FileActionsController get _actions => widget.actions;

  @override
  void initState() {
    super.initState();
    _browser.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_browser, _actions]),
      builder: (context, _) => PopScope(
        canPop: !_browser.canGoUp && !_actions.hasSelection,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          if (_actions.hasSelection) {
            _actions.clearSelection();
          } else {
            _browser.goUp();
          }
        },
        child: Scaffold(
          appBar: _actions.hasSelection ? _selectionBar() : _browseBar(),
          body: _buildBody(_browser.state),
          bottomNavigationBar: _clipboardBar(),
        ),
      ),
    );
  }

  PreferredSizeWidget _browseBar() {
    return AppBar(
      leading: _browser.canGoUp
          ? IconButton(
              tooltip: 'Up',
              icon: const Icon(Icons.arrow_upward),
              onPressed: _browser.goUp,
            )
          : null,
      title: Text(_browser.currentPath, overflow: TextOverflow.ellipsis),
      actions: [
        IconButton(
          tooltip: 'New folder',
          icon: const Icon(Icons.create_new_folder_outlined),
          onPressed: _createFolder,
        ),
        IconButton(
          tooltip: 'Refresh',
          icon: const Icon(Icons.refresh),
          onPressed: _browser.refresh,
        ),
      ],
    );
  }

  PreferredSizeWidget _selectionBar() {
    final count = _actions.selected.length;
    return AppBar(
      leading: IconButton(
        tooltip: 'Clear selection',
        icon: const Icon(Icons.close),
        onPressed: _actions.clearSelection,
      ),
      title: Text('$count selected'),
      actions: [
        if (count == 1)
          IconButton(
            tooltip: 'Rename',
            icon: const Icon(Icons.drive_file_rename_outline),
            onPressed: _rename,
          ),
        IconButton(
          tooltip: 'Pack',
          icon: const Icon(Icons.archive_outlined),
          onPressed: _pack,
        ),
        IconButton(
          tooltip: 'Copy',
          icon: const Icon(Icons.copy),
          onPressed: _actions.copySelection,
        ),
        IconButton(
          tooltip: 'Move',
          icon: const Icon(Icons.drive_file_move_outline),
          onPressed: _actions.moveSelection,
        ),
        IconButton(
          tooltip: 'Delete',
          icon: const Icon(Icons.delete_outline),
          onPressed: _delete,
        ),
      ],
    );
  }

  Widget? _clipboardBar() {
    final clipboard = _actions.clipboard;
    if (clipboard == null) return null;
    return ClipboardBar(
      clipboard: clipboard,
      onPaste: () => _report(_actions.paste()),
      onCancel: _actions.cancelClipboard,
    );
  }

  Future<void> _createFolder() async {
    final name = await NameDialog.show(
      context,
      title: 'New folder',
      action: 'Create',
    );
    if (name != null) await _report(_actions.createFolder(name));
  }

  Future<void> _rename() async {
    final name = await NameDialog.show(
      context,
      title: 'Rename',
      action: 'Rename',
      initialName: _actions.selectedName(),
    );
    if (name != null) await _report(_actions.renameSelected(name));
  }

  Future<void> _delete() async {
    final count = _actions.selected.length;
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Delete',
      message: 'Delete $count item(s)? This cannot be undone.',
      action: 'Delete',
    );
    if (confirmed) await _report(_actions.deleteSelected());
  }

  Future<void> _pack() async {
    final selected = _actions.selected.toList()..sort();
    final name = await NameDialog.show(
      context,
      title: 'Pack into archive',
      action: 'Pack',
      initialName: ArchiveNames.suggestedArchiveName(selected),
    );
    if (name == null || !mounted) return;
    final archiveName = ArchiveNames.withExtension(name);
    final task = widget.archiveRunner.pack(
      baseDirectory: _browser.currentPath,
      selectedPaths: selected,
      outputPath: p.join(_browser.currentPath, archiveName),
    );
    final succeeded = await _runArchive(
      'Packing $archiveName',
      task,
      'Packed into $archiveName',
    );
    if (succeeded) _actions.clearSelection();
  }

  Future<void> _open(FileEntry entry) async {
    if (entry.isDirectory) {
      await _browser.enter(entry);
      return;
    }
    if (!ArchiveNames.isArchive(entry.path)) return;
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Unpack',
      message: 'Unpack ${entry.name} into this folder?',
      action: 'Unpack',
    );
    if (!confirmed || !mounted) return;
    final destination = await ArchiveNames.freeDestination(
      _browser.currentPath,
      entry.path,
    );
    if (!mounted) return;
    final task = widget.archiveRunner.unpack(
      archivePath: entry.path,
      destinationDirectory: destination,
    );
    await _runArchive(
      'Unpacking ${entry.name}',
      task,
      'Unpacked into ${p.basename(destination)}',
    );
  }

  Future<bool> _runArchive(
    String title,
    ArchiveTask task,
    String success,
  ) async {
    final outcome = await ArchiveProgressDialog.show(
      context,
      title: title,
      task: task,
    );
    await _browser.refresh();
    if (!mounted) return outcome.succeeded;
    final error = outcome.error;
    final message = error == null
        ? success
        : ArchiveErrorMessages.describe(error);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
    return outcome.succeeded;
  }

  Future<void> _report(Future<String?> operation) async {
    final error = await operation;
    if (error == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
  }

  Widget _buildBody(BrowserState state) {
    return switch (state) {
      BrowserLoading() => const Center(child: CircularProgressIndicator()),
      BrowserFailed(:final message) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _browser.refresh,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
      BrowserLoaded(:final entries) when entries.isEmpty => const Center(
        child: Text('This folder is empty'),
      ),
      BrowserLoaded(:final entries) => ListView.builder(
        itemCount: entries.length,
        itemBuilder: (context, index) {
          final entry = entries[index];
          return EntryTile(
            entry: entry,
            selected: _actions.isSelected(entry),
            onTap: () =>
                _actions.hasSelection ? _actions.toggle(entry) : _open(entry),
            onLongPress: () => _actions.toggle(entry),
          );
        },
      ),
    };
  }
}
