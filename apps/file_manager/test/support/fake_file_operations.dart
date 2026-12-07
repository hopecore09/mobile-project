import 'package:file_manager/src/data/file_operation_exception.dart';
import 'package:file_manager/src/data/file_operations.dart';

class FakeFileOperations implements FileOperations {
  final List<String> calls = [];
  String? failWith;

  Future<void> _record(String call) async {
    calls.add(call);
    final message = failWith;
    if (message != null) throw FileOperationException(message);
  }

  @override
  Future<void> createDirectory(String parentPath, String name) =>
      _record('mkdir $parentPath $name');

  @override
  Future<void> rename(String path, String newName) =>
      _record('rename $path $newName');

  @override
  Future<void> delete(String path) => _record('delete $path');

  @override
  Future<void> copy(String sourcePath, String targetDirectory) =>
      _record('copy $sourcePath $targetDirectory');

  @override
  Future<void> move(String sourcePath, String targetDirectory) =>
      _record('move $sourcePath $targetDirectory');
}
