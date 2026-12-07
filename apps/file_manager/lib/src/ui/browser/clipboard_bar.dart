import 'package:material_ui/material_ui.dart';

import '../actions/file_clipboard.dart';

class ClipboardBar extends StatelessWidget {
  final FileClipboard clipboard;
  final VoidCallback onPaste;
  final VoidCallback onCancel;

  const ClipboardBar({
    super.key,
    required this.clipboard,
    required this.onPaste,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final verb = clipboard.mode == ClipboardMode.copy ? 'Copy' : 'Move';
    return BottomAppBar(
      child: Row(
        children: [
          Expanded(child: Text('$verb ${clipboard.paths.length} item(s)')),
          TextButton(onPressed: onCancel, child: const Text('Cancel')),
          FilledButton(onPressed: onPaste, child: const Text('Paste here')),
        ],
      ),
    );
  }
}
