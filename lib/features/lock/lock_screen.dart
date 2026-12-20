import 'package:flutter/material.dart';

import '../../core/strings/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/common.dart';
import '../../data/repositories/midad_store.dart';
import '../../data/security/backup_crypto.dart';

/// Optional PIN lock (BRD §12.2). Drafts stay in memory behind the lock.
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
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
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
                obscureText: true,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  labelText: AppStrings.pinField,
                  errorText: error,
                ),
                onSubmitted: (_) => _try(),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: MidadPrimaryButton(
                  label: AppStrings.startUsing,
                  height: 52,
                  onPressed: _try,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _try() {
    final prefs = widget.store.prefs;
    if (BackupCrypto.verifyPin(ctl.text, prefs.pinHash, prefs.pinSalt)) {
      widget.onUnlocked();
    } else {
      setState(() => error = AppStrings.pinWrong);
    }
  }
}
