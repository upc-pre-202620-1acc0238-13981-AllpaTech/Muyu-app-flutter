import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../core/theme/muyu_colors.dart';
import '../../../core/theme/muyu_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../plot_approval/domain/farmer_plot.dart';
import '../../plot_approval/domain/plot_activity.dart';
import '../../plot_approval/domain/plot_finance.dart';

/// Kotlin milestone art: list uses `milestone_*.png`, the record form uses `payment0X.png`.
class MilestoneArtwork extends StatelessWidget {
  const MilestoneArtwork({
    super.key,
    required this.milestoneKey,
    this.size = 44,
    this.catalog = false,
  });

  final String milestoneKey;
  final double size;
  final bool catalog;

  static String assetFor(String key, {required bool catalog}) {
    final normalized = key.toLowerCase();
    if (catalog) {
      return switch (normalized) {
        'irrigation' => 'assets/images/payment02.png',
        'fertilization' => 'assets/images/payment01.png',
        'harvest' => 'assets/images/payment03.png',
        _ => 'assets/images/payment04.png',
      };
    }
    return switch (normalized) {
      'irrigation' => 'assets/images/milestone_irrigation.png',
      'fertilization' => 'assets/images/milestone_fertilization.png',
      'harvest' => 'assets/images/milestone_harvest.png',
      _ => 'assets/images/milestone_planting.png',
    };
  }

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      assetFor(milestoneKey, catalog: catalog),
      width: size,
      height: size,
      filterQuality: FilterQuality.high,
      errorBuilder: (_, _, _) => Icon(Icons.image_outlined, size: size, color: const Color(0xFF777777)),
    );
  }
}

/// Shows an evidence photo stored as a `data:` URL (Kotlin and Flutter) or a
/// web address, with a neutral placeholder when there is none.
class EvidencePhoto extends StatelessWidget {
  const EvidencePhoto({super.key, required this.uri, this.height = 220});

  final String uri;
  final double height;

  @override
  Widget build(BuildContext context) {
    Widget placeholder() => Container(
      height: height,
      color: MuyuColors.pageGray,
      alignment: Alignment.center,
      child: const Icon(
        Icons.image_not_supported_outlined,
        color: MuyuColors.mutedFooter,
        size: 40,
      ),
    );

    Widget image;
    if (uri.startsWith('data:')) {
      final comma = uri.indexOf(',');
      try {
        image = Image.memory(
          base64Decode(uri.substring(comma + 1)),
          height: height,
          width: double.infinity,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => placeholder(),
        );
      } on FormatException {
        image = placeholder();
      }
    } else if (uri.startsWith('http')) {
      image = Image.network(
        uri,
        height: height,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => placeholder(),
      );
    } else {
      image = placeholder();
    }
    return ClipRRect(borderRadius: BorderRadius.circular(16), child: image);
  }
}

/// Label and colors for a milestone status, shared by farmer and merchant.
class MilestoneStatusChip extends StatelessWidget {
  const MilestoneStatusChip({super.key, required this.milestone});
  final MilestoneState milestone;

  @override
  Widget build(BuildContext context) {
    final es = Localizations.localeOf(context).languageCode == 'es';
    final (label, background, foreground) = switch (milestone.status) {
      MilestoneState.statusApproved => (
        es ? 'Aprobado' : 'Approved',
        MuyuColors.approvedBg,
        MuyuColors.forest,
      ),
      MilestoneState.statusSubmitted => (
        es ? 'En revisión' : 'In review',
        MuyuColors.financedBackground,
        MuyuColors.financedText,
      ),
      MilestoneState.statusQueued => (
        es ? 'Sin enviar' : 'Not sent',
        MuyuColors.offlineBackground,
        MuyuColors.offlineText,
      ),
      MilestoneState.statusNeedsCorrection => (
        es ? 'Por corregir' : 'Needs correction',
        MuyuColors.dangerBackground,
        MuyuColors.dangerMessage,
      ),
      _ => (es ? 'Pendiente' : 'Pending', MuyuColors.pendingBackground, MuyuColors.pendingText),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(20)),
      child: Text(
        label,
        style: TextStyle(color: foreground, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// The plot's milestone plan, with an optional action on each milestone.
class MilestonePlanCard extends StatelessWidget {
  const MilestonePlanCard({super.key, required this.milestones, this.actionLabel, this.onAction});

  final List<MilestoneState> milestones;

  /// Text of the button for a milestone, or null when it has no action.
  final String? Function(MilestoneState milestone)? actionLabel;
  final void Function(MilestoneState milestone)? onAction;

  @override
  Widget build(BuildContext context) {
    final es = Localizations.localeOf(context).languageCode == 'es';
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: MuyuColors.forest),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            es ? 'Hitos de producción' : 'Production milestones',
            style: MuyuTextStyles.bodyBold,
          ),
          const SizedBox(height: 6),
          for (final (index, milestone) in milestones.indexed) ...[
            if (index > 0) const Divider(height: 20),
            Row(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: MuyuColors.skip,
                  child: Text('${index + 1}', style: const TextStyle(color: MuyuColors.forest)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    MilestoneState.title(milestone.key, es: es),
                    style: MuyuTextStyles.bodySemiBold,
                  ),
                ),
                MilestoneStatusChip(milestone: milestone),
              ],
            ),
            if (milestone.needsCorrection && milestone.reviewComment.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 40),
                child: Text(
                  '${es ? 'Motivo' : 'Reason'}: ${milestone.reviewComment}',
                  style: const TextStyle(color: MuyuColors.dangerMessage),
                ),
              ),
            if (actionLabel?.call(milestone) case final label?)
              Padding(
                padding: const EdgeInsets.only(top: 10, left: 40),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.tonal(
                    onPressed: onAction == null ? null : () => onAction!(milestone),
                    child: Text(label),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// Kotlin `CycleMilestonesCard` on a funded plot: amounts and status, no per-row buttons.
class CycleMilestonesCard extends StatelessWidget {
  const CycleMilestonesCard({super.key, required this.plot});

  final FarmerPlot plot;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final states = plot.milestoneStates.isEmpty ? MilestoneState.seed() : plot.milestoneStates;
    final amounts = PlotFinance.disbursement(PlotFinance.parseAmount(plot.amount));
    final currentKey = plot.currentMilestone?.key;
    final currentIndex = MilestoneState.planKeys.indexOf(currentKey ?? '').clamp(0, 3);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: MuyuColors.forest),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.plotMilestonesAmount(PlotFinance.formatAmount(PlotFinance.parseAmount(plot.amount))),
            style: const TextStyle(
              fontFamily: MuyuFonts.urbanist,
              fontWeight: FontWeight.w800,
              fontSize: 14,
              color: Color(0x99000000),
            ),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < MilestoneState.planKeys.length; i++) ...[
            if (i > 0) ...[
              const SizedBox(height: 10),
              const Divider(height: 1, color: Color(0x14000000)),
              const SizedBox(height: 10),
            ],
            _CycleMilestoneLine(
              index: i,
              currentIndex: currentIndex,
              state: states.where((item) => item.key == MilestoneState.planKeys[i]).firstOrNull ??
                  MilestoneState(key: MilestoneState.planKeys[i], status: MilestoneState.statusPending),
              amount: PlotFinance.formatAmount(amounts[i]),
              harvestDate: plot.harvestDate,
            ),
          ],
        ],
      ),
    );
  }
}

class _CycleMilestoneLine extends StatelessWidget {
  const _CycleMilestoneLine({
    required this.index,
    required this.currentIndex,
    required this.state,
    required this.amount,
    required this.harvestDate,
  });

  final int index;
  final int currentIndex;
  final MilestoneState state;
  final String amount;
  final String harvestDate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final es = Localizations.localeOf(context).languageCode == 'es';
    final title = MilestoneState.title(state.key, es: es);
    final status = () {
      if (state.isApproved) return l10n.plotApproved;
      if (state.isSubmitted) return l10n.plotStatusSubmitted;
      if (state.needsCorrection) return l10n.plotNeedsCorrection;
      if (index > currentIndex) return l10n.plotStatusUpcoming;
      return l10n.plotStatusPendingMilestone;
    }();
    final detail = () {
      if (state.isApproved || state.isSubmitted || state.isQueued) {
        return l10n.plotMilestoneDetail(state.isSubmitted ? l10n.plotStatusSubmitted : (state.recordedAt.ifBlank('—')), amount);
      }
      if (index > currentIndex) {
        final estimated = state.key == 'harvest' && harvestDate.trim().isNotEmpty ? harvestDate : l10n.plotStatusUpcoming;
        return l10n.plotMilestoneUpcoming(estimated, amount);
      }
      return l10n.plotEvidenceNotRecorded(amount);
    }();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${index + 1}. $title · $status',
          style: const TextStyle(
            fontFamily: MuyuFonts.urbanist,
            fontWeight: FontWeight.w600,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          detail,
          style: const TextStyle(
            fontFamily: MuyuFonts.urbanist,
            fontSize: 14,
            color: Color(0x80000000),
          ),
        ),
      ],
    );
  }
}

extension on String {
  String ifBlank(String fallback) => trim().isEmpty ? fallback : this;
}

/// Coordinates written like Kotlin `PlotFinance.formatCoordinates`: `13.5310 S, 71.9670 W`.
String formatCoordinates(double latitude, double longitude) {
  final lat = '${latitude.abs().toStringAsFixed(4)} ${latitude < 0 ? 'S' : 'N'}';
  final lng = '${longitude.abs().toStringAsFixed(4)} ${longitude < 0 ? 'W' : 'E'}';
  return '$lat, $lng';
}
