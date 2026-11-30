enum EntryType {
  file(0),

  directory(1);

  final int code;

  const EntryType(this.code);
}
