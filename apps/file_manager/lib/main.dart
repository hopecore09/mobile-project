import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'src/app.dart';
import 'src/data/local_file_operations.dart';
import 'src/data/local_file_system_repository.dart';

void main() {
  runApp(
    FileManagerApp(
      repository: const LocalFileSystemRepository(),
      operations: const LocalFileOperations(),
      rootPath: Directory.current.path,
    ),
  );
}
