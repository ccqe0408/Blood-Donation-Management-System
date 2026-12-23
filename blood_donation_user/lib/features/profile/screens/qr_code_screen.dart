import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../../features/auth/bloc/auth_bloc.dart';
import '../../../features/auth/bloc/auth_state.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/cplus.dart';
import '../../../shared/failure.dart';

/// What the donor's QR code holds. [issuedAt] lets the admin app turn away an
/// old screenshot; it must stay in step with the admin app's reader.
String donorQrPayload(UserModel user, DateTime issuedAt) => jsonEncode({
      'userId': user.id,
      if (user.bloodNo != null) 'bloodNo': user.bloodNo,
      'name': user.fullName,
      'issuedAt': issuedAt.millisecondsSinceEpoch,
    });

/// Once the phone's clock is this far out, the admin app takes the code for
/// an old screenshot.
const qrClockTolerance = Duration(minutes: 10);

class QrCodeScreen extends StatefulWidget {
  const QrCodeScreen({super.key});

  @override
  State<QrCodeScreen> createState() => _QrCodeScreenState();
}

class _QrCodeScreenState extends State<QrCodeScreen> {
  static const refreshEvery = Duration(seconds: 30);
  late final Timer _refresh;
  DateTime _issuedAt = DateTime.now();
  Duration? _clockError;

  @override
  void initState() {
    super.initState();
    _refresh = Timer.periodic(refreshEvery, (_) => setState(() => _issuedAt = DateTime.now()));
    _easyToScan(true);
    _checkClock();
  }

  /// A bright screen that stays on while the code is shown; back to how the
  /// donor had it afterwards. The code still shows where a phone or browser
  /// does not allow this.
  static Future<void> _easyToScan(bool on) async {
    try {
      await WakelockPlus.toggle(enable: on);
    } catch (e) {
      debugPrint('QR: could not change keeping the screen on: $e');
    }
    try {
      final screen = ScreenBrightness.instance;
      await (on ? screen.setApplicationScreenBrightness(1) : screen.resetApplicationScreenBrightness());
    } catch (e) {
      debugPrint('QR: could not change the brightness: $e');
    }
  }

  Future<void> _checkClock() async {
    try {
      final error = await context.read<AuthRepository>().clockError();
      if (mounted && error != null && error.abs() > qrClockTolerance) setState(() => _clockError = error);
    } catch (e) {
      // Without a connection there is nothing to compare with.
      debugPrint('QR: the clock could not be checked: $e');
    }
  }

  @override
  void dispose() {
    _refresh.cancel();
    _easyToScan(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final authState = context.read<AuthBloc>().state as AuthAuthenticated;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.myQrCode)),
      body: LiveData<UserModel?>(
        create: () => context.read<UserRepository>().userStream(authState.userId),
        builder: (context, user) {
          if (user == null) return const SizedBox.shrink();
          final clockError = _clockError;
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: Column(children: [
                if (clockError != null) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: AppTheme.waitSoft, borderRadius: BorderRadius.circular(14)),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Icon(Icons.schedule_rounded, color: AppTheme.wait, size: 20),
                      const SizedBox(width: 10),
                      Expanded(child: Text(l10n.qrClockWrong(clockError.abs().inMinutes))),
                    ]),
                  ),
                  const SizedBox(height: 20),
                ],
                // The donor's own brand-red code (round dots), which the donor prefers.
                CPlusCard(
                  padding: const EdgeInsets.all(22),
                  child: QrImageView(
                    data: donorQrPayload(user, _issuedAt),
                    version: QrVersions.auto, size: 250,
                    eyeStyle: const QrEyeStyle(color: AppTheme.primary),
                    dataModuleStyle: const QrDataModuleStyle(color: AppTheme.primaryDark),
                  ),
                ),
                const SizedBox(height: 24),
                Text(user.fullName, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
                if (user.bloodNo != null) ...[
                  const SizedBox(height: 6),
                  Text(user.bloodNo!,
                      style: const TextStyle(color: AppTheme.inkSecondary, fontSize: 16, fontWeight: FontWeight.w500, letterSpacing: 0.4, fontFeatures: [FontFeature.tabularFigures()])),
                ],
                const SizedBox(height: 8),
                Text(l10n.showToAdmin, style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: 4),
                Text(l10n.qrRefreshes, textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppTheme.textSecondary)),
              ]),
            ),
          );
        },
      ),
    );
  }
}
