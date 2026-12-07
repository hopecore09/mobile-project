import 'package:material_ui/material_ui.dart';

import 'archiving/archive_task.dart';
import 'data/file_operations.dart';
import 'data/file_system_repository.dart';
import 'permissions/storage_permission.dart';
import 'ui/actions/file_actions_controller.dart';
import 'ui/browser/browser_controller.dart';
import 'ui/browser/browser_screen.dart';
import 'ui/permissions/storage_gate.dart';

class FileManagerApp extends StatefulWidget {
  final FileSystemRepository repository;
  final FileOperations operations;
  final ArchiveRunner archiveRunner;
  final StoragePermission storagePermission;
  final String rootPath;

  const FileManagerApp({
    super.key,
    required this.repository,
    required this.operations,
    required this.archiveRunner,
    required this.storagePermission,
    required this.rootPath,
  });

  @override
  State<FileManagerApp> createState() => _FileManagerAppState();
}

class _FileManagerAppState extends State<FileManagerApp> {
  late final BrowserController _browser = BrowserController(
    repository: widget.repository,
    rootPath: widget.rootPath,
  );
  late final FileActionsController _actions = FileActionsController(
    operations: widget.operations,
    browser: _browser,
  );

  @override
  void dispose() {
    _actions.dispose();
    _browser.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'File Manager',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
      ),
      home: StorageGate(
        permission: widget.storagePermission,
        builder: (_) => BrowserScreen(
          controller: _browser,
          actions: _actions,
          archiveRunner: widget.archiveRunner,
        ),
      ),
    );
  }
}
