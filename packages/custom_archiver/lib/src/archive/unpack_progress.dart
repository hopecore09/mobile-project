import '../api/archive_progress.dart';
import '../api/archiver_error.dart';
import '../api/archiver_exception.dart';
import 'archive_header.dart';

class UnpackProgress {
  final ArchiveHeader header;
  final ArchiveProgressCallback? onProgress;
  var _entriesCompleted = 0;
  var _bytesProcessed = 0;
  var _sizeSum = 0;

  UnpackProgress(this.header, this.onProgress);

  void checkCanStartEntry() {
    if (_entriesCompleted >= header.entryCount) {
      throw const ArchiverException(
        ArchiverError.invalidFormat,
        'Archive has more entries than entryCount',
      );
    }
  }

  void checkFits(int originalSize) {
    if (originalSize > header.totalOriginalSize - _sizeSum) {
      throw const ArchiverException(
        ArchiverError.sizeMismatch,
        'Entry sizes exceed totalOriginalSize',
      );
    }
  }

  void checkComplete() {
    if (_entriesCompleted != header.entryCount) {
      throw ArchiverException(
        ArchiverError.invalidFormat,
        'Archive has $_entriesCompleted entries, expected ${header.entryCount}',
      );
    }
    if (_sizeSum != header.totalOriginalSize) {
      throw ArchiverException(
        ArchiverError.sizeMismatch,
        'Entry sizes sum to $_sizeSum, expected ${header.totalOriginalSize}',
      );
    }
  }

  void addBytes(int count, String path) {
    _bytesProcessed += count;
    _report(path);
  }

  void completeEntry(int originalSize, String path) {
    _entriesCompleted++;
    _sizeSum += originalSize;
    _report(path);
  }

  void _report(String path) {
    onProgress?.call(
      ArchiveProgress(
        entriesCompleted: _entriesCompleted,
        entriesTotal: header.entryCount,
        bytesProcessed: _bytesProcessed,
        bytesTotal: header.totalOriginalSize,
        currentPath: path,
      ),
    );
  }
}
