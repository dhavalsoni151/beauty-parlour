import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// The title of a New Visit step, with dots showing how far along it is.
class StepHeader extends StatelessWidget {
  final String title;
  final IconData icon;
  final int step;
  final Widget? trailing;
  const StepHeader(this.title, this.icon, {super.key, required this.step, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.primary, size: 20),
          const SizedBox(width: 8),
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          ?trailing,
          const Spacer(),
          // Steps indicator
          Row(
            children: List.generate(
              3,
              (i) => Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Container(
                  width: i == step ? 20 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: i <= step ? AppColors.primary : AppColors.divider,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
