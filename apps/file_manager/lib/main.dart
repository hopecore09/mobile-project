import 'package:material_ui/material_ui.dart';

import 'src/app.dart';
import 'src/archiving/isolate_archive_runner.dart';
import 'src/data/local_file_operations.dart';
import 'src/data/local_file_system_repository.dart';
import 'src/permissions/handler_storage_permission.dart';
import 'src/permissions/start_directory.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final rootPath = await StartDirectory.resolve();
  runApp(
    FileManagerApp(
      repository: const LocalFileSystemRepository(),
      operations: const LocalFileOperations(),
      archiveRunner: const IsolateArchiveRunner(),
      storagePermission: const HandlerStoragePermission(),
      rootPath: rootPath,
    ),
  );
}
