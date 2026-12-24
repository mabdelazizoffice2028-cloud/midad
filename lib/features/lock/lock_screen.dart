import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';
import '../../data/repositories/midad_store.dart';
import '../../data/security/backup_crypto.dart';

/// Optional PIN lock (BRD §12.2). Drafts stay in memory behind the lock.
///
/// Wrong entries are counted in the store (persisted outside the backup
/// payload, so a restart does not clear them) and, from the fifth
/// failure, impose an escalating wait (review item 3-5). There is no
/// in-app PIN recovery; the screen says so plainly instead of implying
/// a reset exists.
class LockScreen extends StatefulWidget {
  final MidadStore store;
  final VoidCallback onUnlocked;
  const LockScreen({super.key, required this.store, required this.onUnlocked});
  @override
  State<LockScreen> createState() => _State();
}

class _State extends State<LockScreen> {
  final ctl = TextEditingController();
  String? error;
  Timer? _ticker;
  bool _checking = false;

  Duration get _wait => widget.store.pinWaitRemaining();
  bool get _waiting => _wait > Duration.zero;

  @override
  void initState() {
    super.initState();
    _startTickerIfWaiting();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    ctl.dispose();
    super.dispose();
  }

  void _startTickerIfWaiting() {
    _ticker?.cancel();
    if (!_waiting) return;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      if (!_waiting) _ticker?.cancel();
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final waitSeconds = (_wait.inMilliseconds / 1000).ceil();
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 48),
              Icon(Icons.lock_outline, size: 56, color: p.primary),
              const SizedBox(height: 16),
              Text(
                AppStrings.appName,
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: p.heading,
                ),
              ),
              Text(AppStrings.enterPin, style: TextStyle(color: p.muted)),
              const SizedBox(height: 20),
              TextField(
                controller: ctl,
                enabled: !_waiting && !_checking,
                autofocus: true,
                obscureText: true,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  labelText: AppStrings.pinField,
                  errorText: _waiting
                      ? AppStrings.pinLockedWait(waitSeconds)
                      : error,
                ),
                onSubmitted: (_) => _try(),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: MidadPrimaryButton(
                  label: AppStrings.startUsing,
                  height: 52,
                  onPressed: _waiting || _checking ? null : _try,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                AppStrings.pinForgotNote,
                textAlign: TextAlign.center,
                style: TextStyle(color: p.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _try() async {
    if (_waiting || _checking) return;
    setState(() => _checking = true);
    final prefs = widget.store.prefs;
    final ok = BackupCrypto.verifyPin(ctl.text, prefs.pinHash, prefs.pinSalt);
    if (ok) {
      await widget.store.resetPinAttempts();
      if (mounted) widget.onUnlocked();
      return;
    }
    ctl.clear();
    await widget.store.recordPinFailure();
    if (!mounted) return;
    setState(() {
      _checking = false;
      error = AppStrings.pinWrong;
    });
    _startTickerIfWaiting();
  }
}
