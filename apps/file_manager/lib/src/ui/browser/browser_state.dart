import '../../domain/file_entry.dart';

sealed class BrowserState {
  const BrowserState();
}

final class BrowserLoading extends BrowserState {
  const BrowserLoading();
}

final class BrowserLoaded extends BrowserState {
  final List<FileEntry> entries;

  const BrowserLoaded(this.entries);
}

final class BrowserFailed extends BrowserState {
  final String message;

  const BrowserFailed(this.message);
}
