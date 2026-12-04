import 'dart:typed_data';

class Crc32 {
  static const int polynomial = 0xEDB88320;
  static const int checkValue = 0xCBF43926;

  static final Uint32List _table = _buildTable();

  var _crc = 0xFFFFFFFF;

  static int of(List<int> bytes) => (Crc32()..add(bytes)).value;

  void add(List<int> bytes) {
    var crc = _crc;
    for (final byte in bytes) {
      crc = _table[(crc ^ byte) & 0xFF] ^ (crc >> 8);
    }
    _crc = crc;
  }

  int get value => (_crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;

  static Uint32List _buildTable() {
    final table = Uint32List(256);
    for (var i = 0; i < 256; i++) {
      var crc = i;
      for (var bit = 0; bit < 8; bit++) {
        crc = (crc & 1) != 0 ? (crc >> 1) ^ polynomial : crc >> 1;
      }
      table[i] = crc;
    }
    return table;
  }
}
