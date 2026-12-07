abstract final class FileNames {
  static String? problem(String name) {
    if (name.trim().isEmpty) return 'Name cannot be empty';
    if (name == '.' || name == '..') return 'Name cannot be "." or ".."';
    if (name.contains('/') || name.contains('\u0000')) {
      return 'Name cannot contain "/"';
    }
    if (name.length > 255) return 'Name is too long';
    return null;
  }
}
