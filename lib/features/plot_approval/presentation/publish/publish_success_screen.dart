import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/muyu_colors.dart';
import '../../../../core/theme/muyu_theme.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../labor_execution/presentation/milestone_widgets.dart';
import '../../domain/farmer_plot.dart';
import '../../domain/plot_status_label.dart';

class PublishSuccessScreen extends StatelessWidget {
  const PublishSuccessScreen({
    super.key,
    required this.plot,
    required this.onViewPlot,
    required this.onHome,
  });

  final FarmerPlot plot;
  final VoidCallback onViewPlot;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final es = Localizations.localeOf(context).languageCode == 'es';
    final farmer = plot.ownerName;
    final published = _publishedLabel(plot.publishedAt);
    final coords = plot.latitude != null && plot.longitude != null
        ? formatCoordinates(plot.latitude!, plot.longitude!)
        : null;
    final accuracy = (plot.rawJson['accuracyMeters'] as num?)?.toInt();

    return Column(
      children: [
        ColoredBox(
          color: MuyuColors.navBar,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.publishFarmerRole(farmer),
                    style: TextStyle(
                      fontFamily: MuyuFonts.urbanist,
                      fontSize: 12,
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: onHome,
                    child: Row(
                      children: [
                        const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 16),
                        const SizedBox(width: 16),
                        Text(
                          l10n.publishResultTitle,
                          style: const TextStyle(
                            fontFamily: MuyuFonts.urbanist,
                            fontWeight: FontWeight.w700,
                            fontSize: 20,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 140),
            children: [
              Text(
                l10n.publishBeforeFunding(published),
                style: const TextStyle(
                  fontFamily: MuyuFonts.urbanist,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: Color(0xFFC56A16),
                ),
              ),
              const SizedBox(height: 16),
              const Center(
                child: CircleAvatar(
                  radius: 32,
                  backgroundColor: MuyuColors.approvedBg,
                  child: Text(
                    '✓',
                    style: TextStyle(
                      color: MuyuColors.planBadgeText,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.publishSuccess,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: MuyuFonts.urbanist,
                  fontWeight: FontWeight.w700,
                  fontSize: 22,
                ),
              ),
              Text(
                l10n.publishSuccessBody(plot.name),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: MuyuFonts.urbanist,
                  fontSize: 14,
                  color: Colors.black.withValues(alpha: 0.55),
                ),
              ),
              const SizedBox(height: 16),
              _Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plot.name,
                      style: const TextStyle(
                        fontFamily: MuyuFonts.urbanist,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Text(
                          '✓',
                          style: TextStyle(
                            color: MuyuColors.planBadgeText,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          plotStatusLabel(plot.status, es: es),
                          style: const TextStyle(
                            fontFamily: MuyuFonts.urbanist,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: MuyuColors.planBadgeText,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      [
                        plot.crop,
                        plot.area,
                        plot.place,
                      ].where((part) => part.isNotEmpty).join(' · '),
                      style: TextStyle(
                        fontFamily: MuyuFonts.urbanist,
                        fontSize: 13,
                        color: Colors.black.withValues(alpha: 0.55),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.publishByFarmer(farmer),
                      style: const TextStyle(
                        fontFamily: MuyuFonts.urbanist,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _Line(l10n.publishFinancingLabel, plot.amount),
                    _Line(l10n.publishPlanLabel, l10n.publishHitos(plot.milestones.ifEmpty('4'))),
                    _Line(l10n.publishPublishedLabel, published),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.publishGpsValid,
                      style: const TextStyle(
                        fontFamily: MuyuFonts.urbanist,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: MuyuColors.forest,
                      ),
                    ),
                    if (coords != null)
                      Text(
                        accuracy != null ? l10n.publishGpsDetail(coords, accuracy) : coords,
                        style: TextStyle(
                          fontFamily: MuyuFonts.urbanist,
                          fontSize: 13,
                          color: Colors.black.withValues(alpha: 0.55),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: MuyuColors.publishInfoBg,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.publishAvailableUnfunded,
                      style: const TextStyle(
                        fontFamily: MuyuFonts.urbanist,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: Color(0xFFC56A16),
                      ),
                    ),
                    Text(
                      l10n.publishAvailableUnfundedBody,
                      style: const TextStyle(
                        fontFamily: MuyuFonts.urbanist,
                        fontSize: 13,
                        color: Color(0xFF6B4A16),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _ActionButton(label: l10n.publishViewPlot, filled: true, onTap: onViewPlot),
              const SizedBox(height: 10),
              _ActionButton(label: l10n.publishGoHome, filled: false, onTap: onHome),
            ],
          ),
        ),
      ],
    );
  }
}

String _publishedLabel(String publishedAt) {
  final ms = int.tryParse(publishedAt);
  if (ms == null || ms <= 0) return publishedAt;
  return DateFormat('d MMM yyyy').format(DateTime.fromMillisecondsSinceEpoch(ms));
}

extension on String {
  String ifEmpty(String fallback) => trim().isEmpty ? fallback : this;
}

class _Card extends StatelessWidget {
  const _Card({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: MuyuColors.softGreen),
      ),
      child: child,
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: MuyuFonts.urbanist,
                fontSize: 14,
                color: Colors.black.withValues(alpha: 0.55),
              ),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontFamily: MuyuFonts.urbanist,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.label, required this.filled, required this.onTap});

  final String label;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: filled ? MuyuColors.olive : Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: filled ? null : Border.all(color: MuyuColors.forest),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: MuyuFonts.urbanist,
              fontWeight: FontWeight.w700,
              fontSize: 18,
              color: filled ? Colors.white : MuyuColors.forest,
            ),
          ),
        ),
      ),
    );
  }
}
