import 'package:flutter/material.dart';

import '../../theme/muyu_colors.dart';
import '../../theme/muyu_theme.dart';
import '../../../l10n/app_localizations.dart';

/// Three numbered dots and the section title, matching Kotlin `PublishStepper`.
class PublishStepper extends StatelessWidget {
  const PublishStepper({super.key, required this.currentStep, required this.section});

  /// 1-based step, as in the Kotlin wizard.
  final int currentStep;
  final String section;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        SizedBox(
          height: 36,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 4,
                      color: currentStep >= 2 ? MuyuColors.stepActive : MuyuColors.stepIdle,
                    ),
                  ),
                  Expanded(
                    child: Container(
                      height: 4,
                      color: currentStep >= 3 ? MuyuColors.stepActive : MuyuColors.stepIdle,
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (var i = 1; i <= 3; i++) _StepDot(index: i, currentStep: currentStep),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                section,
                style: TextStyle(
                  fontFamily: MuyuFonts.urbanist,
                  fontWeight: FontWeight.w900,
                  fontSize: 14,
                  color: Colors.black.withValues(alpha: 0.6),
                ),
              ),
            ),
            Text(
              l10n.publishStep(currentStep, 3),
              style: TextStyle(
                fontFamily: MuyuFonts.urbanist,
                fontWeight: FontWeight.w900,
                fontSize: 14,
                color: Colors.black.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StepDot extends StatelessWidget {
  const _StepDot({required this.index, required this.currentStep});

  final int index;
  final int currentStep;

  @override
  Widget build(BuildContext context) {
    final completed = index < currentStep;
    final active = index <= currentStep;
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: active ? MuyuColors.stepActive : MuyuColors.stepIdle,
        shape: BoxShape.circle,
      ),
      child: completed
          ? const Icon(Icons.check, size: 18, color: Colors.white)
          : Text(
              '$index',
              style: TextStyle(
                fontFamily: MuyuFonts.urbanist,
                fontWeight: FontWeight.w700,
                fontSize: 20,
                color: active ? const Color(0xFFFFFEFE) : MuyuColors.forest,
              ),
            ),
    );
  }
}
