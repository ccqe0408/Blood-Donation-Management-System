import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../config/theme.dart';
import '../l10n/app_localizations.dart';

/// How long a save may take before the donor is told it did not get through:
/// without a connection Firestore waits for one rather than failing.
const actionTimeout = Duration(seconds: 20);

/// What went wrong, in the donor's language; never the raw English error.
String failureText(AppLocalizations l10n, Object error) {
  final code = error is FirebaseException ? error.code : '';
  if (error is TimeoutException || const {'unavailable', 'deadline-exceeded', 'network-request-failed'}.contains(code)) {
    return l10n.errNetwork;
  }
  return switch (code) {
    'permission-denied' => l10n.errNotAllowed,
    'too-many-requests' => l10n.errTooManyAttempts,
    'wrong-password' || 'invalid-credential' => l10n.incorrectPassword,
    'email-already-in-use' => l10n.errEmailInUse,
    'invalid-email' => l10n.errInvalidEmail,
    'weak-password' => l10n.passwordRule,
    _ => l10n.errTryAgain,
  };
}

/// Tells the donor [error] stopped what they asked for, with a Retry button.
void showFailure(BuildContext context, Object error, {VoidCallback? onRetry}) {
  final l10n = AppLocalizations.of(context)!;
  debugPrint('Action failed: $error');
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(failureText(l10n, error)),
      backgroundColor: AppTheme.error,
      action: onRetry == null ? null : SnackBarAction(label: l10n.retry, textColor: Colors.white, onPressed: onRetry),
    ));
}

void showDone(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text), backgroundColor: AppTheme.ok));

/// Runs [action]; a failure is shown with Retry. True when it went through.
Future<bool> runAction(BuildContext context, Future<void> Function() action) async {
  try {
    await action().timeout(actionTimeout);
    return true;
  } catch (e) {
    if (context.mounted) {
      showFailure(context, e, onRetry: () {
        if (context.mounted) runAction(context, action);
      });
    }
    return false;
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner();
  @override
  Widget build(BuildContext context) =>
      const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white));
}

/// A main button that locks and shows progress until [onPressed] finishes, so
/// a second tap cannot send the same thing twice.
class ActionButton extends StatefulWidget {
  final String label;
  final Future<void> Function()? onPressed;
  final IconData? icon;
  final Color? color;
  const ActionButton({super.key, required this.label, required this.onPressed, this.icon, this.color});

  @override
  State<ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<ActionButton> {
  bool _busy = false;

  Future<void> _run() async {
    setState(() => _busy = true);
    try {
      await widget.onPressed!();
    } catch (e) {
      if (mounted) showFailure(context, e, onRetry: () => mounted ? _run() : null);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final onPressed = _busy || widget.onPressed == null ? null : _run;
    final style = widget.color == null ? null : ElevatedButton.styleFrom(backgroundColor: widget.color);
    final child = _busy ? const _Spinner() : Text(widget.label, textAlign: TextAlign.center);
    return widget.icon == null || _busy
        ? ElevatedButton(style: style, onPressed: onPressed, child: child)
        : ElevatedButton.icon(style: style, onPressed: onPressed, icon: Icon(widget.icon), label: child);
  }
}

/// Asks before doing something, then does it inside the dialog: the buttons
/// lock while it runs, and a failure is explained there with Retry. True when
/// it was done.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  required Future<void> Function() action,
}) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ConfirmDialog(title: title, message: message, confirmLabel: confirmLabel, action: action),
    ) ??
    false;

class _ConfirmDialog extends StatefulWidget {
  final String title, message, confirmLabel;
  final Future<void> Function() action;
  const _ConfirmDialog({required this.title, required this.message, required this.confirmLabel, required this.action});
  @override
  State<_ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<_ConfirmDialog> {
  bool _busy = false;
  Object? _error;

  Future<void> _run() async {
    setState(() => _busy = true);
    try {
      await widget.action().timeout(actionTimeout);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      debugPrint('${widget.confirmLabel} failed: $e');
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(widget.title),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.message),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(failureText(l10n, _error!), style: const TextStyle(color: AppTheme.error)),
          ],
        ]),
        actions: [
          TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: Text(l10n.goBack)),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.error),
            onPressed: _busy ? null : _run,
            child: _busy ? const _Spinner() : Text(_error == null ? widget.confirmLabel : l10n.retry),
          ),
        ],
      ),
    );
  }
}

/// A short question with nothing to run: true to go on.
Future<bool> askToGoOn(BuildContext context, {required String title, required String message, required String goOn}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(AppLocalizations.of(ctx)!.goBack)),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: Text(goOn)),
        ],
      ),
    ) ??
    false;

/// Shown in place of content that could not be read.
class LoadProblem extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;
  const LoadProblem({super.key, required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.cloud_off_outlined, size: 40, color: AppTheme.muted),
          const SizedBox(height: 12),
          Text(failureText(l10n, error), textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: 16),
          OutlinedButton(onPressed: onRetry, child: Text(l10n.retry)),
        ]),
      ),
    );
  }
}

/// Shows live data: a spinner until the first value, then [builder]. When it
/// cannot be read, or nothing has come after [slowAfter], says so and offers
/// Retry instead of spinning for ever. [create] runs again only when [watch]
/// changes or the donor retries, not on every rebuild.
class LiveData<T> extends StatefulWidget {
  final Stream<T> Function() create;
  final Widget Function(BuildContext context, T data) builder;
  final Object? watch;
  final Widget? loading;

  /// In place of the problem screen, for a part of a page that is better left
  /// out than shown broken.
  final Widget? onProblem;
  const LiveData({super.key, required this.create, required this.builder, this.watch, this.loading, this.onProblem});

  static const slowAfter = Duration(seconds: 12);

  @override
  State<LiveData<T>> createState() => _LiveDataState<T>();
}

class _LiveDataState<T> extends State<LiveData<T>> {
  StreamSubscription<T>? _sub;
  Timer? _slow;
  (T,)? _data;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void didUpdateWidget(LiveData<T> old) {
    super.didUpdateWidget(old);
    if (old.watch != widget.watch) _listen();
  }

  void _listen() {
    _sub?.cancel();
    _slow?.cancel();
    _error = null;
    if (_data == null) {
      _slow = Timer(LiveData.slowAfter, () {
        if (mounted && _data == null) setState(() => _error ??= TimeoutException('No data yet'));
      });
    }
    _sub = widget.create().listen((data) {
      _slow?.cancel();
      if (mounted) {
        setState(() {
          _data = (data,);
          _error = null;
        });
      }
    }, onError: (Object e) {
      debugPrint('Could not read data: $e');
      _slow?.cancel();
      // What is already on screen stays; only an empty page shows the problem.
      if (mounted && _data == null) setState(() => _error = e);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _slow?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data != null) return widget.builder(context, data.$1);
    if (_error != null) {
      return widget.onProblem ?? LoadProblem(error: _error!, onRetry: () => setState(_listen));
    }
    return widget.loading ?? const Center(child: CircularProgressIndicator());
  }
}
