import 'dart:async';

import 'package:custom_archiver/custom_archiver.dart';
import 'package:material_ui/material_ui.dart';

import '../../archiving/archive_task.dart';

final class ArchiveOutcome {
  final Object? error;

  const ArchiveOutcome(this.error);

  bool get succeeded => error == null;
}

class ArchiveProgressDialog extends StatefulWidget {
  final String title;
  final ArchiveTask task;

  const ArchiveProgressDialog({
    super.key,
    required this.title,
    required this.task,
  });

  static Future<ArchiveOutcome> show(
    BuildContext context, {
    required String title,
    required ArchiveTask task,
  }) async {
    final outcome = await showDialog<ArchiveOutcome>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ArchiveProgressDialog(title: title, task: task),
    );
    return outcome ?? const ArchiveOutcome(null);
  }

  @override
  State<ArchiveProgressDialog> createState() => _ArchiveProgressDialogState();
}

class _ArchiveProgressDialogState extends State<ArchiveProgressDialog> {
  StreamSubscription<ArchiveProgress>? _subscription;
  ArchiveProgress? _progress;
  var _cancelling = false;

  @override
  void initState() {
    super.initState();
    _subscription = widget.task.progress.listen(
      (progress) => setState(() => _progress = progress),
    );
    widget.task.done.then(
      (_) => _close(const ArchiveOutcome(null)),
      onError: (Object error) => _close(ArchiveOutcome(error)),
    );
  }

  void _close(ArchiveOutcome outcome) {
    if (mounted) Navigator.of(context).pop(outcome);
  }

  void _cancel() {
    setState(() => _cancelling = true);
    widget.task.cancel();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = _progress;
    final fraction = progress?.fraction;
    return PopScope(
      canPop: false,
      child: AlertDialog(
        title: Text(widget.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LinearProgressIndicator(value: fraction),
            const SizedBox(height: 12),
            Text(
              fraction == null ? 'Preparing…' : '${(fraction * 100).round()}%',
            ),
            if (progress?.currentPath case final path?)
              Text(path, maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _cancelling ? null : _cancel,
            child: Text(_cancelling ? 'Cancelling…' : 'Cancel'),
          ),
        ],
      ),
    );
  }
}
