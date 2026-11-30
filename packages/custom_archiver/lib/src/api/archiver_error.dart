enum ArchiverError {
  invalidMagic,

  unsupportedVersion,

  truncatedData,

  crcMismatch,

  unsafePath,

  sizeMismatch,

  invalidFormat,

  cancelled,
}
