import 'dart:async';
import 'package:flutter/material.dart';
import '../config/errors.dart';
import '../config/theme.dart';

/// Why something could not be loaded, with a button to try again.
class LoadError extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;
  const LoadError({super.key, required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.cloud_off_outlined, size: 32, color: AppTheme.muted),
          const SizedBox(height: 10),
          Text(friendlyError(error), textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.inkSecondary)),
          const SizedBox(height: 8),
          TextButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh, size: 18), label: const Text('Try again')),
        ]),
      ),
    );
  }
}

/// Shows a live query: a spinner until the first answer, then [builder], or
/// what went wrong and a retry. The stream is made once, so a rebuild of the
/// screen does not drop it back to loading.
class StreamView<T> extends StatefulWidget {
  final Stream<T> Function() stream;
  final Widget Function(BuildContext context, T data) builder;
  /// For pages that own the whole screen: wraps the spinner and the error, so
  /// there is still a title bar to go back from.
  final Widget Function(Widget child)? placeholder;
  const StreamView({super.key, required this.stream, required this.builder, this.placeholder});

  @override
  State<StreamView<T>> createState() => _StreamViewState<T>();
}

class _StreamViewState<T> extends State<StreamView<T>> {
  StreamSubscription<T>? _sub;
  bool _loaded = false;
  late T _data;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  void _listen() {
    _sub?.cancel();
    _sub = widget.stream().listen(
      (data) { if (mounted) setState(() { _data = data; _loaded = true; _error = null; }); },
      onError: (Object e) { if (mounted) setState(() => _error = e); },
    );
  }

  void _retry() {
    setState(() { _error = null; _loaded = false; });
    _listen();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loaded && _error == null) return widget.builder(context, _data);
    final child = _error != null
        ? LoadError(error: _error!, onRetry: _retry)
        : const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()));
    return widget.placeholder?.call(child) ?? child;
  }
}
