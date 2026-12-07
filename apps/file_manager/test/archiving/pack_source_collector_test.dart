import 'dart:io';

import 'package:custom_archiver/custom_archiver.dart';
import 'package:file_manager/src/archiving/local_file_source.dart';
import 'package:file_manager/src/archiving/pack_source_collector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

const _collector = PackSourceCollector();

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('collector_test_');
  });

  tearDown(() async {
    await root.delete(recursive: true);
  });

  String at(String relative) => p.join(root.path, relative);

  Future<void> writeFile(String relative, String content) async {
    final file = File(at(relative));
    await file.parent.create(recursive: true);
    await file.writeAsString(content);
  }

  List<String> describe(List<PackSource> sources) => [
    for (final source in sources)
      switch (source) {
        DirectorySource(:final path) => 'dir $path',
        FileSource(:final path, :final length) => 'file $path $length',
      },
  ];

  test(
    'walks selected folders recursively with relative posix paths',
    () async {
      await writeFile('a/one.txt', '1');
      await writeFile('a/sub/two.txt', '22');
      await writeFile('top.txt', '333');
      final sources = await _collector.collect(root.path, [
        at('a'),
        at('top.txt'),
      ]);
      expect(describe(sources), [
        'dir a',
        'file a/one.txt 1',
        'dir a/sub',
        'file a/sub/two.txt 2',
        'file top.txt 3',
      ]);
      final file = sources[1] as LocalFileSource;
      expect(file.filePath, at('a/one.txt'));
    },
  );

  test('does not follow a directory symlink that loops back', () async {
    await writeFile('a/one.txt', '1');
    await Link(at('a/link')).create(at('a'));
    final sources = await _collector.collect(root.path, [at('a')]);
    expect(describe(sources), ['dir a', 'file a/one.txt 1']);
  });

  test('includes a symlink to a file with the target content', () async {
    await writeFile('real.txt', 'abcd');
    await Link(at('alias.txt')).create(at('real.txt'));
    final sources = await _collector.collect(root.path, [at('alias.txt')]);
    expect(describe(sources), ['file alias.txt 4']);
    final read = await (sources.single as FileSource)
        .open()
        .expand((chunk) => chunk)
        .toList();
    expect(String.fromCharCodes(read), 'abcd');
  });

  test('skips broken links and empty selections', () async {
    await Link(at('broken')).create(at('missing'));
    expect(await _collector.collect(root.path, [at('broken')]), isEmpty);
    expect(await _collector.collect(root.path, []), isEmpty);
  });

  test('includes empty folders', () async {
    await Directory(at('empty')).create();
    final sources = await _collector.collect(root.path, [at('empty')]);
    expect(describe(sources), ['dir empty']);
  });

  test('rejects a selection outside the base directory', () async {
    await expectLater(
      _collector.collect(at('a'), [root.path]),
      throwsArgumentError,
    );
  });

  test('stops at a directory when cancelled during traversal', () async {
    await writeFile('a/one.txt', '1');
    await writeFile('a/sub/two.txt', '22');
    await writeFile('a/sub/deep/three.txt', '333');
    final token = CancellationToken();
    final collector = PackSourceCollector(
      onDirectory: (path) {
        if (p.basename(path) == 'sub') token.cancel();
      },
    );
    await expectLater(
      collector.collect(root.path, [at('a')], cancellationToken: token),
      throwsA(
        isA<ArchiverException>().having(
          (e) => e.code,
          'code',
          ArchiverError.cancelled,
        ),
      ),
    );
  });
}
