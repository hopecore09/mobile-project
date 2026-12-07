enum ClipboardMode { copy, move }

class FileClipboard {
  final List<String> paths;
  final ClipboardMode mode;

  const FileClipboard(this.paths, this.mode);
}
