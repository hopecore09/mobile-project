abstract final class FileSizeFormat {
  static const List<String> _units = ['B', 'KB', 'MB', 'GB', 'TB'];

  static String format(int bytes) {
    if (bytes < 1024) return '$bytes B';
    var value = bytes.toDouble();
    var unit = 0;
    while (value >= 1024 && unit < _units.length - 1) {
      value /= 1024;
      unit++;
    }
    return '${value.toStringAsFixed(1)} ${_units[unit]}';
  }
}
