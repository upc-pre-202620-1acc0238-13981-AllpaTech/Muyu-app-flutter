import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/designsystem/components/green_title_header.dart';
import '../../../../core/designsystem/components/muyu_controls.dart';
import '../../../../core/designsystem/components/plot_photo.dart';
import '../../../../core/theme/muyu_colors.dart';
import '../../../../core/theme/muyu_theme.dart';
import '../../../../l10n/app_localizations.dart';
import '../../application/farmer_plots_controller.dart';
import '../../domain/farmer_plot.dart';
import '../../domain/farmer_plot_repository.dart';
import '../../domain/plot_finance.dart';
import '../../domain/plot_status_label.dart';
import '../../../climate_monitoring/application/weather_controller.dart';
import '../../../climate_monitoring/presentation/weather_alert_screen.dart';
import '../../../labor_execution/application/evidence_queue.dart';
import '../../../labor_execution/application/milestone_evidence_service.dart';
import '../../../labor_execution/presentation/milestone_widgets.dart';
import '../../../labor_execution/presentation/request_extension_screen.dart';
import '../../../labor_execution/presentation/select_milestone_screen.dart';
import '../publish/publish_plot_screen.dart';
import '../visits/farmer_visits_card.dart';
import '../../../plot_financing/presentation/harvest/harvest_delivery_screens.dart';

class FarmerPlotDetailScreen extends ConsumerStatefulWidget {
  const FarmerPlotDetailScreen({super.key, required this.plot});
  final FarmerPlot plot;

  @override
  ConsumerState<FarmerPlotDetailScreen> createState() => _FarmerPlotDetailScreenState();
}

class _FarmerPlotDetailScreenState extends ConsumerState<FarmerPlotDetailScreen> {
  late FarmerPlot plot = widget.plot;
  bool busy = false;
  bool failed = false;

  bool get es => Localizations.localeOf(context).languageCode == 'es';

  Future<void> edit() async {
    final updated = await Navigator.push<FarmerPlot>(
      context,
      MaterialPageRoute(builder: (_) => PublishPlotScreen(existing: plot)),
    );
    if (updated != null && mounted) setState(() => plot = updated);
  }

  Future<void> delete() async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(es ? '¿Eliminar esta parcela?' : 'Delete this plot?'),
        content: Text(
          es
              ? 'Se eliminará del servidor y no se puede deshacer.'
              : 'It will be removed from the server and cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(es ? 'Cancelar' : 'Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: MuyuColors.errorBorder),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(es ? 'Eliminar' : 'Delete'),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      await ref.read(farmerPlotsProvider.notifier).delete(plot.id);
      if (mounted) Navigator.pop(context, true);
    } on PlotException {
      if (mounted) {
        setState(() {
          busy = false;
          failed = true;
        });
      }
    }
  }

  Future<void> recordEvidence() async {
    final shown = ref.read(evidenceQueueProvider.notifier).withQueued(plot);
    final result = await Navigator.of(context).push<EvidenceSubmission>(
      MaterialPageRoute(builder: (_) => SelectMilestoneScreen(plot: shown)),
    );
    if (result == null || !mounted) return;
    setState(() => plot = result.plot);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.queued
              ? (es
                    ? 'Sin señal: la evidencia quedó guardada y se enviará desde Sincronizar.'
                    : 'No signal: the evidence was saved and will be sent from Sync.')
              : (es ? 'Evidencia enviada al comerciante.' : 'Evidence sent to the merchant.'),
        ),
      ),
    );
  }

  Future<void> requestExtension() async {
    final updated = await Navigator.of(context).push<FarmerPlot>(
      MaterialPageRoute(builder: (_) => RequestExtensionScreen(plot: plot)),
    );
    if (updated != null && mounted) setState(() => plot = updated);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(evidenceQueueProvider);
    ref.listen(farmerPlotsProvider, (previous, next) {
      final updated = next.value?.where((item) => item.id == plot.id).firstOrNull;
      if (updated != null && updated != plot) setState(() => plot = updated);
    });
    final live =
        ref.watch(farmerPlotsProvider).value?.where((item) => item.id == plot.id).firstOrNull ?? plot;
    final shown = ref.read(evidenceQueueProvider.notifier).withQueued(live);
    final editable = !live.isFunded;
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: MuyuColors.background,
      body: Column(
        children: [
          GreenTitleHeader(
            title: live.isFunded ? (es ? 'Parcela ${live.name}' : '${live.name} plot') : live.name,
            onBack: () => Navigator.pop(context),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                PlotPhoto(
                  source: live.imageUri,
                  description: live.name,
                  height: live.isFunded ? 180 : 239,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(19, 16, 19, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (live.isFunded) _FundedHero(plot: live) else _Hero(plot: live),
                      if (!live.isFunded) ...[
                        const SizedBox(height: 16),
                        _Card(
                          title: es ? 'Información de la parcela' : 'Plot information',
                          rows: {
                            es ? 'Cultivo' : 'Crop': live.crop,
                            es ? 'Área' : 'Area': live.area,
                            es ? 'Cosecha' : 'Harvest': live.harvestDate,
                            es ? 'Ubicación' : 'Location': live.place,
                            es ? 'Ciclo' : 'Cycle': live.cycle,
                          },
                        ),
                        const SizedBox(height: 16),
                        _Card(
                          title: es ? 'Estado financiero' : 'Financial status',
                          rows: {
                            es ? 'Monto' : 'Amount': live.amount,
                            es ? 'Etapa' : 'Stage': live.stage,
                            es ? 'Progreso' : 'Progress': '${live.progress}%',
                            es ? 'Hitos' : 'Milestones': live.milestones,
                          },
                        ),
                      ],
                      if (live.isFunded) ...[
                        const SizedBox(height: 16),
                        FarmerHarvestNotice(plot: live),
                        const SizedBox(height: 16),
                        CycleMilestonesCard(plot: shown),
                        const SizedBox(height: 20),
                        MuyuActionButton(
                          label: l10n.plotRecordEvidence,
                          color: MuyuColors.action,
                          enabled: !busy,
                          onTap: () => recordEvidence(),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: busy ? null : requestExtension,
                          child: Text(
                            l10n.plotRequestExtension,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontFamily: MuyuFonts.urbanist,
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                              color: MuyuColors.olive,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      FarmerVisitsCard(plotId: live.id),
                      if (failed)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            es ? 'No se pudo completar la operación.' : 'The operation failed.',
                            style: const TextStyle(color: MuyuColors.errorBorder),
                          ),
                        ),
                      const SizedBox(height: 20),
                      MuyuActionButton(
                        label: es ? 'Ver alerta climática' : 'View weather alert',
                        color: MuyuColors.olive,
                        onTap: () => Navigator.of(context).push<void>(
                          MaterialPageRoute(builder: (_) => WeatherAlertScreen(plot: live)),
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (editable) ...[
                        MuyuActionButton(
                          label: es ? 'Editar parcela' : 'Edit plot',
                          color: MuyuColors.olive,
                          enabled: !busy,
                          onTap: () => edit(),
                        ),
                        const SizedBox(height: 10),
                        MuyuActionButton(
                          label: es ? 'Eliminar parcela' : 'Delete plot',
                          color: MuyuColors.logoutRed,
                          enabled: !busy,
                          onTap: () => delete(),
                        ),
                      ] else
                        Text(
                          es
                              ? 'Una parcela financiada ya no puede editarse ni eliminarse.'
                              : 'A funded plot can no longer be edited or deleted.',
                          textAlign: TextAlign.center,
                        ),
                      if (busy)
                        const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FundedHero extends StatelessWidget {
  const _FundedHero({required this.plot});
  final FarmerPlot plot;

  @override
  Widget build(BuildContext context) {
    final es = Localizations.localeOf(context).languageCode == 'es';
    final funded = es ? 'Financiada' : 'Financed';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            PeruFlag(),
            SizedBox(width: 6),
            Text(
              'PERU',
              style: TextStyle(
                fontFamily: MuyuFonts.urbanist,
                fontSize: 12,
                color: Color(0xFF555555),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          es ? 'Parcela ${plot.name} · $funded' : '${plot.name} plot · $funded',
          style: const TextStyle(
            fontFamily: MuyuFonts.urbanist,
            fontWeight: FontWeight.w600,
            fontSize: 21,
            color: MuyuColors.forest,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${plot.crop} · ${plot.area}',
          style: const TextStyle(fontSize: 16, color: Color(0x80000000)),
        ),
        Text(
          '${plot.place} · ${PlotFinance.cycleLabel(plot.harvestDate)}',
          style: const TextStyle(fontSize: 16, color: Color(0x80000000)),
        ),
      ],
    );
  }
}

class _Hero extends ConsumerWidget {
  const _Hero({required this.plot});
  final FarmerPlot plot;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final es = Localizations.localeOf(context).languageCode == 'es';
    final weather = ref.watch(weatherAlertProvider(plot));
    final temperature = weather.value?.temperature;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: MuyuColors.forest),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const PeruFlag(),
              const SizedBox(width: 8),
              Text(
                es ? 'PERÚ' : 'PERU',
                style: const TextStyle(
                  fontFamily: MuyuFonts.urbanist,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              InkWell(
                onTap: () => Navigator.of(context)
                    .push<void>(MaterialPageRoute(builder: (_) => WeatherAlertScreen(plot: plot))),
                child: Row(
                  children: [
                    const Icon(Icons.wb_cloudy_outlined, size: 30, color: MuyuColors.action),
                    const SizedBox(width: 6),
                    Text(
                      temperature == null ? '—°C' : '${temperature.round()}°C',
                      style: const TextStyle(
                        fontFamily: MuyuFonts.urbanist,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  plot.name,
                  style: const TextStyle(
                    fontFamily: MuyuFonts.urbanist,
                    fontWeight: FontWeight.w600,
                    fontSize: 21,
                    color: MuyuColors.forest,
                  ),
                ),
              ),
              Container(
                height: 23,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: plot.isFunded ? MuyuColors.financedBackground : MuyuColors.approvedBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  plotStatusLabel(plot.status, es: es),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: plot.isFunded ? MuyuColors.financedText : MuyuColors.forest,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${plot.crop} · ${plot.area} · ${plot.place}',
            style: const TextStyle(fontSize: 16, color: Color(0x80000000)),
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: plot.progress.clamp(0, 100) / 100,
            minHeight: 8,
            borderRadius: BorderRadius.circular(8),
            color: MuyuColors.action,
            backgroundColor: MuyuColors.skip,
          ),
          const SizedBox(height: 6),
          Text(
            '${plot.progress}% · ${plotStageLabel(plot.stage, es: es)}',
            style: const TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.rows});
  final String title;
  final Map<String, String> rows;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: MuyuColors.forest),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: MuyuTextStyles.bodyBold),
        const SizedBox(height: 10),
        for (final row in rows.entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Expanded(
                  child: Text(row.key, style: const TextStyle(color: MuyuColors.mutedFooter)),
                ),
                Expanded(
                  child: Text(row.value.isEmpty ? '—' : row.value, textAlign: TextAlign.end),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
