import 'package:flutter/material.dart';

import '../../../core/designsystem/components/green_title_header.dart';
import '../../../core/theme/muyu_colors.dart';
import '../../../core/theme/muyu_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../plot_approval/domain/farmer_plot.dart';
import '../../plot_approval/domain/plot_activity.dart';
import '../../plot_approval/domain/plot_finance.dart';
import '../application/milestone_evidence_service.dart';
import 'milestone_widgets.dart';
import 'record_evidence_screen.dart';

/// Kotlin `SelectMilestoneScreen`: pick which cycle step to record.
class SelectMilestoneScreen extends StatelessWidget {
  const SelectMilestoneScreen({super.key, required this.plot});

  final FarmerPlot plot;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final es = Localizations.localeOf(context).languageCode == 'es';
    final states = plot.milestoneStates.isEmpty ? MilestoneState.seed() : plot.milestoneStates;
    return Scaffold(
      backgroundColor: MuyuColors.background,
      body: Column(
        children: [
          GreenTitleHeader(title: l10n.evidenceSelectTitle, onBack: () => Navigator.pop(context)),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              children: [
                Text(
                  '${plot.name}  ·  ${_titleCase(plot.crop)}  ·  ${l10n.evidenceSeason(PlotFinance.seasonYear(plot.harvestDate))}',
                  style: const TextStyle(
                    fontFamily: MuyuFonts.urbanist,
                    fontSize: 14,
                    color: Color(0x8C000000),
                  ),
                ),
                const SizedBox(height: 16),
                for (final key in MilestoneState.planKeys) ...[
                  _MilestoneChoice(
                    state:
                        states.where((item) => item.key == key).firstOrNull ??
                        MilestoneState(key: key, status: MilestoneState.statusPending),
                    title: MilestoneState.title(key, es: es),
                    hint: MilestoneState.hint(key, es: es),
                    onTap: () async {
                      final result = await Navigator.of(context).push<EvidenceSubmission>(
                        MaterialPageRoute(
                          builder: (_) => RecordEvidenceScreen(plot: plot, milestoneKey: key),
                        ),
                      );
                      if (result != null && context.mounted) Navigator.pop(context, result);
                    },
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MilestoneChoice extends StatelessWidget {
  const _MilestoneChoice({
    required this.state,
    required this.title,
    required this.hint,
    required this.onTap,
  });

  final MilestoneState state;
  final String title;
  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final enabled = state.canRecord;
    final status = switch (state.status) {
      MilestoneState.statusApproved => l10n.plotApproved,
      MilestoneState.statusSubmitted => l10n.plotStatusSubmitted,
      MilestoneState.statusQueued => l10n.plotStatusSubmitted,
      MilestoneState.statusNeedsCorrection => l10n.plotNeedsCorrection,
      _ => l10n.plotStatusPendingMilestone,
    };
    final chipBg = state.isApproved
        ? MuyuColors.approvedBg
        : state.needsCorrection
        ? MuyuColors.pendingBackground
        : const Color(0xFFF1F1F1);
    final chipFg = state.isApproved
        ? MuyuColors.forest
        : state.needsCorrection
        ? MuyuColors.pendingText
        : const Color(0xFF555555);
    return Material(
      color: enabled ? Colors.white : const Color(0xFFF4F4F4),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: enabled && !state.isApproved ? MuyuColors.forest : const Color(0x14000000),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              MilestoneArtwork(milestoneKey: state.key, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontFamily: MuyuFonts.urbanist,
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      hint,
                      style: const TextStyle(
                        fontFamily: MuyuFonts.urbanist,
                        fontSize: 13,
                        color: Color(0x73000000),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(color: chipBg, borderRadius: BorderRadius.circular(16)),
                child: Text(
                  status,
                  style: TextStyle(
                    fontFamily: MuyuFonts.urbanist,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                    color: chipFg,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _titleCase(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return trimmed;
  return trimmed[0].toUpperCase() + trimmed.substring(1);
}
