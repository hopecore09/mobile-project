enum StorageAccess { granted, denied, permanentlyDenied }

abstract interface class StoragePermission {
  Future<StorageAccess> check();

  Future<StorageAccess> request();

  Future<bool> openSettings();
}
