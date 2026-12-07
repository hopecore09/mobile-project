import 'package:material_ui/material_ui.dart';

import '../../permissions/storage_permission.dart';

class StorageGate extends StatefulWidget {
  final StoragePermission permission;
  final WidgetBuilder builder;

  const StorageGate({
    super.key,
    required this.permission,
    required this.builder,
  });

  @override
  State<StorageGate> createState() => _StorageGateState();
}

class _StorageGateState extends State<StorageGate> with WidgetsBindingObserver {
  StorageAccess? _access;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  Future<void> _start() async {
    final access = await widget.permission.check();
    if (access == StorageAccess.granted) {
      _update(access);
      return;
    }
    _update(await widget.permission.request());
  }

  Future<void> _recheck() async => _update(await widget.permission.check());

  Future<void> _request() async => _update(await widget.permission.request());

  Future<void> _openSettings() async {
    await widget.permission.openSettings();
    await _recheck();
  }

  void _update(StorageAccess access) {
    if (mounted) setState(() => _access = access);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _access != null &&
        _access != StorageAccess.granted) {
      _recheck();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return switch (_access) {
      null => const Scaffold(body: Center(child: CircularProgressIndicator())),
      StorageAccess.granted => widget.builder(context),
      final access => PermissionDeniedScreen(
        permanentlyDenied: access == StorageAccess.permanentlyDenied,
        onRequest: _request,
        onOpenSettings: _openSettings,
      ),
    };
  }
}

class PermissionDeniedScreen extends StatelessWidget {
  final bool permanentlyDenied;
  final VoidCallback onRequest;
  final VoidCallback onOpenSettings;

  const PermissionDeniedScreen({
    super.key,
    required this.permanentlyDenied,
    required this.onRequest,
    required this.onOpenSettings,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('File Manager')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.folder_off_outlined, size: 64),
              const SizedBox(height: 16),
              const Text(
                'Storage access is needed',
                style: TextStyle(fontSize: 20),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                permanentlyDenied
                    ? 'Access was denied. Allow "All files access" for File Manager in the system settings to browse, change and archive your files.'
                    : 'File Manager needs access to your files to browse, change and archive them.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              if (!permanentlyDenied)
                FilledButton(
                  onPressed: onRequest,
                  child: const Text('Grant access'),
                ),
              TextButton(
                onPressed: onOpenSettings,
                child: const Text('Open settings'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
