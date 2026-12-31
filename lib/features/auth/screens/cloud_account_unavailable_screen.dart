import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../shared/widgets/og_widgets.dart';

class CloudAccountUnavailableScreen extends StatelessWidget {
  const CloudAccountUnavailableScreen({super.key, this.title = 'Online account'});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.soil,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.cream),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/onboarding');
            }
          },
        ),
        title: Text(title, style: AppTypography.displayM(color: AppColors.cream)),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(28, 24, 28, 32),
          children: [
            Text(
              'Sign-in is unavailable for now.',
              style: AppTypography.displayL(),
            ),
            const SizedBox(height: 16),
            Text(
              AppConstants.cloudAccountUnavailableMessage,
              style: AppTypography.bodyM(color: AppColors.warmGray),
            ),
            const SizedBox(height: 28),
            OGButton(
              label: 'Continue on this phone',
              onPressed: () => context.go('/onboarding'),
            ),
          ],
        ),
      ),
    );
  }
}
