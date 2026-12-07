import 'package:material_ui/material_ui.dart';

import 'browser_controller.dart';
import 'browser_state.dart';
import 'entry_tile.dart';

class BrowserScreen extends StatefulWidget {
  final BrowserController controller;

  const BrowserScreen({super.key, required this.controller});

  @override
  State<BrowserScreen> createState() => _BrowserScreenState();
}

class _BrowserScreenState extends State<BrowserScreen> {
  BrowserController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _controller.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) => PopScope(
        canPop: !_controller.canGoUp,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _controller.goUp();
        },
        child: Scaffold(
          appBar: AppBar(
            leading: _controller.canGoUp
                ? IconButton(
                    tooltip: 'Up',
                    icon: const Icon(Icons.arrow_upward),
                    onPressed: _controller.goUp,
                  )
                : null,
            title: Text(
              _controller.currentPath,
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              IconButton(
                tooltip: 'Refresh',
                icon: const Icon(Icons.refresh),
                onPressed: _controller.refresh,
              ),
            ],
          ),
          body: _buildBody(_controller.state),
        ),
      ),
    );
  }

  Widget _buildBody(BrowserState state) {
    return switch (state) {
      BrowserLoading() => const Center(child: CircularProgressIndicator()),
      BrowserFailed(:final message) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _controller.refresh,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
      BrowserLoaded(:final entries) when entries.isEmpty => const Center(
        child: Text('This folder is empty'),
      ),
      BrowserLoaded(:final entries) => ListView.builder(
        itemCount: entries.length,
        itemBuilder: (context, index) => EntryTile(
          entry: entries[index],
          onTap: () => _controller.enter(entries[index]),
        ),
      ),
    };
  }
}
