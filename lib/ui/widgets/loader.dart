import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../theme.dart';

/// Loads data with [load] and rebuilds whenever app data changes.
class Loader<T> extends StatefulWidget {
  final Future<T> Function(AppState s) load;
  final Widget Function(BuildContext context, T data) builder;
  const Loader({super.key, required this.load, required this.builder});
  @override
  State<Loader<T>> createState() => _LoaderState<T>();
}

class _LoaderState<T> extends State<Loader<T>> {
  Future<T>? _f;
  int _v = -1;
  int? _bid;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (_f == null || _v != s.version || _bid != s.business?.id) {
      _v = s.version;
      _bid = s.business?.id;
      _f = widget.load(s);
    }
    return FutureBuilder<T>(
      future: _f,
      builder: (c, snap) {
        if (snap.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Error: ${snap.error}', style: const TextStyle(color: ZColors.red)),
            ),
          );
        }
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        return widget.builder(c, snap.data as T);
      },
    );
  }
}
