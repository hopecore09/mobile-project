import 'package:material_ui/material_ui.dart';

import '../../domain/file_names.dart';

class NameDialog extends StatefulWidget {
  final String title;
  final String action;
  final String initialName;

  const NameDialog({
    super.key,
    required this.title,
    required this.action,
    this.initialName = '',
  });

  static Future<String?> show(
    BuildContext context, {
    required String title,
    required String action,
    String initialName = '',
  }) {
    return showDialog<String>(
      context: context,
      builder: (_) =>
          NameDialog(title: title, action: action, initialName: initialName),
    );
  }

  @override
  State<NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<NameDialog> {
  late final TextEditingController _text = TextEditingController(
    text: widget.initialName,
  );
  String? _problem;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _text.text.trim();
    final problem = FileNames.problem(name);
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _text,
        autofocus: true,
        decoration: InputDecoration(errorText: _problem),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: Text(widget.action)),
      ],
    );
  }
}
