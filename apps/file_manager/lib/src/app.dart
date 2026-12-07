import 'package:material_ui/material_ui.dart';

import 'data/file_system_repository.dart';
import 'ui/browser/browser_controller.dart';
import 'ui/browser/browser_screen.dart';

class FileManagerApp extends StatefulWidget {
  final FileSystemRepository repository;
  final String rootPath;

  const FileManagerApp({
    super.key,
    required this.repository,
    required this.rootPath,
  });

  @override
  State<FileManagerApp> createState() => _FileManagerAppState();
}

class _FileManagerAppState extends State<FileManagerApp> {
  late final BrowserController _controller = BrowserController(
    repository: widget.repository,
    rootPath: widget.rootPath,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'File Manager',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
      ),
      home: BrowserScreen(controller: _controller),
    );
  }
}
