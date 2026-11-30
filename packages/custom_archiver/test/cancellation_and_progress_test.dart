import 'package:custom_archiver/custom_archiver.dart';
import 'package:test/test.dart';

void main() {
  group('CancellationToken', () {
    test('is not cancelled initially', () {
      final token = CancellationToken();
      expect(token.isCancelled, isFalse);
      expect(token.throwIfCancelled, returnsNormally);
    });

    test('throws cancelled error after cancel', () {
      final token = CancellationToken()..cancel();
      expect(token.isCancelled, isTrue);
      expect(
        token.throwIfCancelled,
        throwsA(
          isA<ArchiverException>().having(
            (e) => e.code,
            'code',
            ArchiverError.cancelled,
          ),
        ),
      );
    });
  });

  group('ArchiveProgress.fraction', () {
    test('is the share of processed bytes', () {
      const progress = ArchiveProgress(
        entriesCompleted: 0,
        entriesTotal: 2,
        bytesProcessed: 25,
        bytesTotal: 100,
        currentPath: 'a.txt',
      );
      expect(progress.fraction, 0.25);
    });

    test('falls back to entries when all entries are empty', () {
      const progress = ArchiveProgress(
        entriesCompleted: 1,
        entriesTotal: 4,
        bytesProcessed: 0,
        bytesTotal: 0,
      );
      expect(progress.fraction, 0.25);
    });

    test('is complete for an empty archive', () {
      const progress = ArchiveProgress(
        entriesCompleted: 0,
        entriesTotal: 0,
        bytesProcessed: 0,
        bytesTotal: 0,
      );
      expect(progress.fraction, 1.0);
    });
  });
}
