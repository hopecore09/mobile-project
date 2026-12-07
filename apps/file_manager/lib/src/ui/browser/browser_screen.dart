import 'package:material_ui/material_ui.dart';

import '../actions/file_actions_controller.dart';
import '../dialogs/confirm_dialog.dart';
import '../dialogs/name_dialog.dart';
import 'browser_controller.dart';
import 'browser_state.dart';
import 'clipboard_bar.dart';
import 'entry_tile.dart';

class BrowserScreen extends StatefulWidget {
  final BrowserController controller;
  final FileActionsController actions;

  const BrowserScreen({
    super.key,
    required this.controller,
    required this.actions,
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
            onTap: () => _actions.hasSelection
                ? _actions.toggle(entry)
                : _browser.enter(entry),
            onLongPress: () => _actions.toggle(entry),
          );
        },
      ),
    };
  }
}
