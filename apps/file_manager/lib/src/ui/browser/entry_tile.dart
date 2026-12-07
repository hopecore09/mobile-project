import 'package:material_ui/material_ui.dart';

import '../../archiving/archive_names.dart';
import '../../domain/file_entry.dart';
import '../format/file_size_format.dart';

class EntryTile extends StatelessWidget {
  final FileEntry entry;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const EntryTile({
    super.key,
    required this.entry,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      selected: selected,
      leading: Icon(
        selected
            ? Icons.check_circle
            : entry.isDirectory
            ? Icons.folder
            : ArchiveNames.isArchive(entry.path)
            ? Icons.archive_outlined
            : Icons.insert_drive_file_outlined,
      ),
      title: Text(entry.name),
      subtitle: entry.isDirectory
          ? null
          : Text(FileSizeFormat.format(entry.size)),
      onTap: onTap,
      onLongPress: onLongPress,
    );
  }
}
