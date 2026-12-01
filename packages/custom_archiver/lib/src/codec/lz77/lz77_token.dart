sealed class Lz77Token {
  const Lz77Token();
}

final class Lz77Literal extends Lz77Token {
  final int byte;

  const Lz77Literal(this.byte);

  @override
  bool operator ==(Object other) => other is Lz77Literal && other.byte == byte;

  @override
  int get hashCode => byte.hashCode;

  @override
  String toString() => 'Lz77Literal($byte)';
}

final class Lz77Match extends Lz77Token {
  final int length;
  final int offset;

  const Lz77Match(this.length, this.offset);

  @override
  bool operator ==(Object other) =>
      other is Lz77Match && other.length == length && other.offset == offset;

  @override
  int get hashCode => Object.hash(length, offset);

  @override
  String toString() => 'Lz77Match(length: $length, offset: $offset)';
}
