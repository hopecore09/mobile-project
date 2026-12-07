import 'package:material_ui/material_ui.dart';

import '../../domain/file_entry.dart';
import '../format/file_size_format.dart';

class EntryTile extends StatelessWidget {
  final FileEntry entry;
  final VoidCallback onTap;

  const EntryTile({super.key, required this.entry, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(
        entry.isDirectory ? Icons.folder : Icons.insert_drive_file_outlined,
      ),
      title: Text(entry.name),
      subtitle: entry.isDirectory
          ? null
          : Text(FileSizeFormat.format(entry.size)),
      onTap: onTap,
    );
  }
}
