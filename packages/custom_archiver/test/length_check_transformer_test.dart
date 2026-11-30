import 'package:custom_archiver/custom_archiver.dart';
import 'package:custom_archiver/src/stream/length_check_transformer.dart';
import 'package:test/test.dart';

Stream<List<int>> _chunks(List<List<int>> chunks) =>
    Stream.fromIterable(chunks);

final _sizeMismatch = isA<ArchiverException>().having(
  (e) => e.code,
  'code',
  ArchiverError.sizeMismatch,
);

void main() {
  test('passes chunks through when the length is exact', () async {
    final stream = _chunks([
      [1, 2],
      [3],
    ]).transform(const LengthCheckTransformer(3));
    expect(await stream.toList(), [
      [1, 2],
      [3],
    ]);
  });

  test('accepts an empty stream with zero expected length', () async {
    final stream = _chunks([]).transform(const LengthCheckTransformer(0));
    expect(await stream.toList(), isEmpty);
  });

  test('fails when the stream yields fewer bytes', () {
    final stream = _chunks([
      [1, 2],
    ]).transform(const LengthCheckTransformer(3));
    expect(stream.toList(), throwsA(_sizeMismatch));
  });

  test('fails before emitting the chunk that exceeds the length', () async {
    final emitted = <List<int>>[];
    final stream = _chunks([
      [1, 2],
      [3, 4],
    ]).transform(const LengthCheckTransformer(3));
    await expectLater(stream.forEach(emitted.add), throwsA(_sizeMismatch));
    expect(emitted, [
      [1, 2],
    ]);
  });

  test('passes source errors through unchanged', () {
    final error = StateError('read failed');
    final stream = Stream<List<int>>.error(error)
        .transform(const LengthCheckTransformer(3));
    expect(stream.toList(), throwsA(same(error)));
  });
}
