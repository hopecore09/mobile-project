import 'package:file_manager/src/permissions/storage_permission.dart';

class FakeStoragePermission implements StoragePermission {
  StorageAccess status;
  StorageAccess onRequest;
  StorageAccess? afterSettings;
  final List<String> calls = [];

  FakeStoragePermission({
    this.status = StorageAccess.granted,
    StorageAccess? onRequest,
    this.afterSettings,
  }) : onRequest = onRequest ?? status;

  @override
  Future<StorageAccess> check() async {
    calls.add('check');
    return status;
  }

  @override
  Future<StorageAccess> request() async {
    calls.add('request');
    status = onRequest;
    return status;
  }

  @override
  Future<bool> openSettings() async {
    calls.add('settings');
    if (afterSettings case final access?) status = access;
    return true;
  }
}
