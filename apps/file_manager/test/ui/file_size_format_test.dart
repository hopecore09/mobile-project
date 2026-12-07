import 'package:file_manager/src/ui/format/file_size_format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formats sizes with binary units', () {
    expect(FileSizeFormat.format(0), '0 B');
    expect(FileSizeFormat.format(1023), '1023 B');
    expect(FileSizeFormat.format(1024), '1.0 KB');
    expect(FileSizeFormat.format(1536), '1.5 KB');
    expect(FileSizeFormat.format(5 * 1024 * 1024), '5.0 MB');
    expect(FileSizeFormat.format(3 * 1024 * 1024 * 1024), '3.0 GB');
  });
}
