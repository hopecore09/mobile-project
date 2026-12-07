import 'dart:io';

import 'package:path/path.dart' as p;

import '../domain/file_names.dart';
import 'file_operation_exception.dart';
import 'file_operations.dart';

class LocalFileOperations implements FileOperations {
  static const int _crossDeviceError = 18;

  final Future<void> Function(String source, String target)? copyFile;
  final Future<FileSystemEntity> Function(
    FileSystemEntity source,
    String target,
  )?
  renameEntity;

  const LocalFileOperations({this.copyFile, this.renameEntity});

  @override
  Future<void> createDirectory(String parentPath, String name) async {
    final target = _childPath(parentPath, name);
    await _ensureFree(target);
    await _guard(() => Directory(target).create());
  }

  @override
  Future<void> rename(String path, String newName) async {
    final target = _childPath(p.dirname(path), newName);
    if (target == path) return;
    final source = await _existing(path);
    await _ensureFree(target);
    await _guard(() => source.rename(target));
  }

  @override
  Future<void> delete(String path) async {
    final source = await _existing(path);
    await _guard(() => source.delete(recursive: source is Directory));
  }

  @override
  Future<void> copy(String sourcePath, String targetDirectory) async {
    final target = await _transferTarget(sourcePath, targetDirectory);
    await _guard(() => _copyAndCleanOnFailure(sourcePath, target));
  }

  @override
  Future<void> move(String sourcePath, String targetDirectory) async {
    final target = await _transferTarget(sourcePath, targetDirectory);
    final source = await _existing(sourcePath);
    try {
      await _rename(source, target);
    } on FileSystemException catch (error) {
      if (error.osError?.errorCode != _crossDeviceError) {
        throw FileOperationException(_describe(error), cause: error);
      }
      await _guard(() async {
        await _copyAndCleanOnFailure(sourcePath, target);
        await source.delete(recursive: source is Directory);
      });
    }
  }

  String _childPath(String parentPath, String name) {
    final problem = FileNames.problem(name);
    if (problem != null) throw FileOperationException(problem);
    return p.join(parentPath, name);
  }

  Future<String> _transferTarget(
    String sourcePath,
    String targetDirectory,
  ) async {
    await _existing(sourcePath);
    final target = p.join(targetDirectory, p.basename(sourcePath));
    if (p.equals(sourcePath, targetDirectory) ||
        p.isWithin(sourcePath, targetDirectory)) {
      throw const FileOperationException(
        'A folder cannot be copied or moved into itself',
      );
    }
    if (p.equals(target, sourcePath)) {
      throw const FileOperationException('The item is already in this folder');
    }
    await _ensureFree(target);
    return target;
  }

  Future<FileSystemEntity> _existing(String path) async {
    return switch (await FileSystemEntity.type(path, followLinks: false)) {
      FileSystemEntityType.directory => Directory(path),
      FileSystemEntityType.link => Link(path),
      FileSystemEntityType.notFound => throw FileOperationException(
        '${p.basename(path)} no longer exists',
      ),
      _ => File(path),
    };
  }

  Future<void> _ensureFree(String target) async {
    final type = await FileSystemEntity.type(target, followLinks: false);
    if (type != FileSystemEntityType.notFound) {
      throw FileOperationException('${p.basename(target)} already exists');
    }
  }

  Future<void> _copyEntity(String source, String target) async {
    switch (await FileSystemEntity.type(source, followLinks: false)) {
      case FileSystemEntityType.directory:
        await Directory(target).create();
        await for (final child in Directory(source).list(followLinks: false)) {
          await _copyEntity(child.path, p.join(target, p.basename(child.path)));
        }
      case FileSystemEntityType.link:
        await Link(target).create(await Link(source).target());
      case FileSystemEntityType.file:
        await _copyFile(source, target);
      default:
        break;
    }
  }

  Future<void> _copyAndCleanOnFailure(String sourcePath, String target) async {
    try {
      await _copyEntity(sourcePath, target);
    } on Object {
      try {
        await _deleteIfPresent(target);
      } on FileSystemException catch (_) {}
      rethrow;
    }
  }

  Future<void> _deleteIfPresent(String path) async {
    switch (await FileSystemEntity.type(path, followLinks: false)) {
      case FileSystemEntityType.directory:
        await Directory(path).delete(recursive: true);
      case FileSystemEntityType.link:
        await Link(path).delete();
      case FileSystemEntityType.file:
        await File(path).delete();
      default:
        break;
    }
  }

  Future<void> _copyFile(String source, String target) async {
    if (copyFile case final copy?) {
      await copy(source, target);
      return;
    }
    await File(source).copy(target);
  }

  Future<FileSystemEntity> _rename(FileSystemEntity source, String target) {
    if (renameEntity case final rename?) {
      return rename(source, target);
    }
    return source.rename(target);
  }

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } on FileSystemException catch (error) {
      throw FileOperationException(_describe(error), cause: error);
    }
  }

  String _describe(FileSystemException error) {
    final reason = error.osError?.message ?? error.message;
    final path = error.path;
    return path == null ? reason : '$reason: ${p.basename(path)}';
  }
}
