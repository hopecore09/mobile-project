import 'dart:io';

import 'package:permission_handler/permission_handler.dart';

import 'storage_permission.dart';

final class HandlerStoragePermission implements StoragePermission {
  const HandlerStoragePermission();

  static const _permissions = [
    Permission.manageExternalStorage,
    Permission.storage,
  ];

  @override
  Future<StorageAccess> check() async {
    if (!Platform.isAndroid) return StorageAccess.granted;
    final statuses = [for (final p in _permissions) await p.status];
    return _combine(statuses);
  }

  @override
  Future<StorageAccess> request() async {
    if (!Platform.isAndroid) return StorageAccess.granted;
    final statuses = <PermissionStatus>[];
    for (final permission in _permissions) {
      final status = await permission.request();
      if (status.isGranted) return StorageAccess.granted;
      statuses.add(status);
    }
    return _combine(statuses);
  }

  @override
  Future<bool> openSettings() => openAppSettings();

  StorageAccess _combine(List<PermissionStatus> statuses) {
    if (statuses.any((s) => s.isGranted)) return StorageAccess.granted;
    if (statuses.any((s) => s.isPermanentlyDenied || s.isRestricted)) {
      return StorageAccess.permanentlyDenied;
    }
    return StorageAccess.denied;
  }
}
