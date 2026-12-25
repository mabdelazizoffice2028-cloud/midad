import 'package:flutter/material.dart';

import '../../core/strings/app_strings.dart';

/// Shown when reading the saved document failed (item 2-3): no seeding,
/// no saving, only a retry. Data on disk is left exactly as it was.
class LoadErrorScreen extends StatelessWidget {
  final VoidCallback onRetry;
  const LoadErrorScreen({super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 56),
              const SizedBox(height: 16),
              Text(
                AppStrings.loadFailedTitle,
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(AppStrings.loadFailedBody, textAlign: TextAlign.center),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: onRetry,
                child: Text(AppStrings.retryLoad),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
