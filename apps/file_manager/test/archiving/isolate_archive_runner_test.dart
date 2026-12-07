import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:custom_archiver/custom_archiver.dart';
import 'package:file_manager/src/archiving/archive_job_exception.dart';
import 'package:file_manager/src/archiving/isolate_archive_runner.dart';
import 'package:file_manager/src/archiving/worker_messages.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _runner = IsolateArchiveRunner();

Matcher _archiverError(ArchiverError code) =>
    throwsA(isA<ArchiverException>().having((e) => e.code, 'code', code));

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('runner_test_');
  });

  tearDown(() async {
    await root.delete(recursive: true);
  });

  String at(String relative) => p.join(root.path, relative);

  Future<void> writeFile(String relative, List<int> bytes) async {
    final file = File(at(relative));
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes);
  }

  Future<void> writeLargeFile(String relative, int length) async {
    final random = Random(7);
    final bytes = Uint8List(length);
    for (var i = 0; i < length; i++) {
      bytes[i] = random.nextInt(256);
    }
    await writeFile(relative, bytes);
  }

  test('packs a selection in an isolate and unpacks it back', () async {
    await writeFile('src/docs/a.txt', 'hello'.codeUnits);
    await writeFile('src/b.bin', List.generate(200000, (i) => i % 251));
    await Directory(at('src/empty')).create();
    final progress = <ArchiveProgress>[];
    final pack = _runner.pack(
      baseDirectory: at('src'),
      selectedPaths: [at('src/docs'), at('src/b.bin'), at('src/empty')],
      outputPath: at('out.hpa'),
    );
    pack.progress.listen(progress.add);
    await pack.done;
    expect(progress, isNotEmpty);
    expect(progress.last.fraction, 1.0);
    final unpack = _runner.unpack(
      archivePath: at('out.hpa'),
      destinationDirectory: at('restored'),
    );
    await unpack.done;
    expect(await File(at('restored/docs/a.txt')).readAsString(), 'hello');
    expect(
      await File(at('restored/b.bin')).readAsBytes(),
      List.generate(200000, (i) => i % 251),
    );
    expect(await Directory(at('restored/empty')).exists(), isTrue);
  });

  test(
    'cancel from the caller stops packing a large file and removes it',
    () async {
      const length = 16 * 1024 * 1024;
      await writeLargeFile('big.bin', length);
      final task = _runner.pack(
        baseDirectory: root.path,
        selectedPaths: [at('big.bin')],
        outputPath: at('big.hpa'),
      );
      var lastBytes = 0;
      var cancelled = false;
      task.progress.listen((progress) {
        lastBytes = progress.bytesProcessed;
        if (!cancelled && progress.bytesProcessed > 0) {
          cancelled = true;
          task.cancel();
        }
      });
      await expectLater(task.done, _archiverError(ArchiverError.cancelled));
      expect(cancelled, isTrue);
      expect(lastBytes, lessThan(length));
      expect(await File(at('big.hpa')).exists(), isFalse);
    },
  );

  test('cancel before the worker is ready still cancels', () async {
    await writeLargeFile('big.bin', 4 * 1024 * 1024);
    final task = _runner.pack(
      baseDirectory: root.path,
      selectedPaths: [at('big.bin')],
      outputPath: at('big.hpa'),
    )..cancel();
    await expectLater(task.done, _archiverError(ArchiverError.cancelled));
    expect(await File(at('big.hpa')).exists(), isFalse);
  });

  test('cancel while unpacking removes the destination folder', () async {
    await writeLargeFile('big.bin', 8 * 1024 * 1024);
    await _runner
        .pack(
          baseDirectory: root.path,
          selectedPaths: [at('big.bin')],
          outputPath: at('big.hpa'),
        )
        .done;
    final task = _runner.unpack(
      archivePath: at('big.hpa'),
      destinationDirectory: at('out'),
    );
    var cancelled = false;
    task.progress.listen((progress) {
      if (!cancelled && progress.bytesProcessed > 0) {
        cancelled = true;
        task.cancel();
      }
    });
    await expectLater(task.done, _archiverError(ArchiverError.cancelled));
    expect(await Directory(at('out')).exists(), isFalse);
  });

  test('reports a damaged archive and removes the destination', () async {
    await writeFile('bad.hpa', 'this is definitely not an archive'.codeUnits);
    final task = _runner.unpack(
      archivePath: at('bad.hpa'),
      destinationDirectory: at('out'),
    );
    await expectLater(task.done, _archiverError(ArchiverError.invalidMagic));
    expect(await Directory(at('out')).exists(), isFalse);
  });

  test('refuses to overwrite an existing archive', () async {
    await writeFile('a.txt', [1]);
    await writeFile('a.hpa', [9, 9]);
    final task = _runner.pack(
      baseDirectory: root.path,
      selectedPaths: [at('a.txt')],
      outputPath: at('a.hpa'),
    );
    await expectLater(task.done, throwsA(isA<ArchiveJobException>()));
    expect(await File(at('a.hpa')).readAsBytes(), [9, 9]);
  });

  test('reports a missing archive as a readable error', () async {
    final task = _runner.unpack(
      archivePath: at('missing.hpa'),
      destinationDirectory: at('out'),
    );
    await expectLater(task.done, throwsA(isA<ArchiveJobException>()));
    expect(await Directory(at('out')).exists(), isFalse);
  });

  test('completes successfully when the worker finishes before exit', () async {
    final task = IsolateArchiveTask.watchEvents();
    task.deliverEvent(const WorkerFinished());
    task.deliverEvent(null);
    await task.done;
  });

  test(
    'reports an unexpected stop when the worker exits without finishing',
    () async {
      final task = IsolateArchiveTask.watchEvents();
      task.deliverEvent(null);
      await expectLater(
        task.done,
        throwsA(
          isA<ArchiveJobException>().having(
            (e) => e.message,
            'message',
            'The archive worker stopped unexpectedly',
          ),
        ),
      );
    },
  );
}
