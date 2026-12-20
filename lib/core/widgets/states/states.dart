import 'package:flutter/material.dart';

import '../../strings/app_strings.dart';
import '../../theme/app_colors.dart';
import '../buttons.dart';

/// Loading / empty / error / success states (BRD §3.6).
class EmptyState extends StatelessWidget {
  final String message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  const EmptyState({
    super.key,
    required this.message,
    this.icon = Icons.auto_stories_outlined,
    this.actionLabel,
    this.onAction,
  });
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
      child: Column(
        children: [
          Icon(icon, size: 48, color: p.primary.withValues(alpha: 0.6)),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: p.muted, height: 1.7),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 16),
            MidadPrimaryButton(label: actionLabel!, onPressed: onAction),
          ],
        ],
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  const ErrorState({
    super.key,
    this.message = AppStrings.errorRetry,
    this.onRetry,
  });
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
      child: Column(
        children: [
          Icon(Icons.error_outline, size: 48, color: p.danger),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: p.text, height: 1.7),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 16),
            MidadSecondaryButton(label: AppStrings.retry, onPressed: onRetry),
          ],
        ],
      ),
    );
  }
}

class LoadingState extends StatelessWidget {
  const LoadingState({super.key});
  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 36),
    child: Center(child: CircularProgressIndicator()),
  );
}

/// Skeleton card placeholder.
class SkeletonCard extends StatelessWidget {
  const SkeletonCard({super.key});
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      height: 120,
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: p.surfaceAlt.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(18),
      ),
    );
  }
}

class SuccessState extends StatelessWidget {
  final String message;
  const SuccessState({super.key, this.message = AppStrings.successDone});
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.check_circle_outline, color: p.success),
        const SizedBox(width: 8),
        Text(message, style: TextStyle(color: p.success)),
      ],
    );
  }
}
