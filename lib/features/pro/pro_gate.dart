import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import 'pro_features.dart';

class ProGate extends ConsumerWidget {
  const ProGate({super.key, required this.child, required this.featureName});

  final Widget child;
  final String featureName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(proFeaturesEnabledProvider);
    if (enabled) return child;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? AppColors.soil : AppColors.parchment,
      appBar: AppBar(
        backgroundColor: AppColors.bark,
        leading: const BackButton(color: AppColors.cream),
        title: Text(featureName, style: AppTypography.displayM(color: AppColors.cream)),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$featureName is a Pro feature.',
              style: AppTypography.bodyM(
                color: isDark ? AppColors.cream : AppColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Pro is marked in Settings. Pricing is not set yet, so testers can turn Pro features on there. No payment is collected.',
              style: AppTypography.bodyS(),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => context.push('/settings'),
              child: const Text('Open Settings'),
            ),
          ],
        ),
      ),
    );
  }
}
