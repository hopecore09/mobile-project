import 'dart:io';

import 'package:path_provider/path_provider.dart';

abstract final class StartDirectory {
  static const androidExternalRoot = '/storage/emulated/0';

  static Future<String> resolve({
    bool? isAndroid,
    Future<bool> Function(String path)? exists,
    Future<String> Function()? documents,
  }) async {
    final android = isAndroid ?? Platform.isAndroid;
    final directoryExists = exists ?? (path) => Directory(path).exists();
    if (android && await directoryExists(androidExternalRoot)) {
      return androidExternalRoot;
    }
    final documentsPath =
        documents ??
        () async => (await getApplicationDocumentsDirectory()).path;
    return documentsPath();
  }
}
