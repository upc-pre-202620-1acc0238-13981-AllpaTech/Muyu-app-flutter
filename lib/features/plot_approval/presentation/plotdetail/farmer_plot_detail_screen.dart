import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/designsystem/components/green_title_header.dart';
import '../../../../core/designsystem/components/muyu_controls.dart';
import '../../../../core/designsystem/components/plot_photo.dart';
import '../../../../core/theme/muyu_colors.dart';
import '../../../../core/theme/muyu_theme.dart';
import '../../../../l10n/app_localizations.dart';
import '../../application/farmer_plots_controller.dart';
import '../../application/plot_visits_controller.dart';
import '../../domain/farmer_plot.dart';
import '../../domain/plot_finance.dart';
import '../../domain/plot_status_label.dart';
import '../../domain/plot_visit.dart';
import '../../../climate_monitoring/application/weather_controller.dart';
import '../../../climate_monitoring/presentation/weather_alert_screen.dart';
import '../../../labor_execution/application/evidence_queue.dart';
import '../../../labor_execution/application/milestone_evidence_service.dart';
import '../../../labor_execution/presentation/milestone_widgets.dart';
import '../../../labor_execution/presentation/request_extension_screen.dart';
import '../../../labor_execution/presentation/select_milestone_screen.dart';
import '../../../plot_financing/presentation/harvest/harvest_delivery_screens.dart';
import '../myplots/farmer_plot_display.dart';
import '../publish/publish_plot_screen.dart';
import '../visits/farmer_visits_card.dart';
import '../visits/visit_requests_screen.dart';

class FarmerPlotDetailScreen extends ConsumerStatefulWidget {
  const FarmerPlotDetailScreen({super.key, required this.plot, this.fromHome = false});
  final FarmerPlot plot;

  /// Kotlin `AvailablePlotScreen` when opened from Home; `MyPlotScreen` from My plots.
  final bool fromHome;

  @override
  ConsumerState<FarmerPlotDetailScreen> createState() => _FarmerPlotDetailScreenState();
}

class _FarmerPlotDetailScreenState extends ConsumerState<FarmerPlotDetailScreen> {
  late FarmerPlot plot = widget.plot;

  bool get es => Localizations.localeOf(context).languageCode == 'es';

  Future<void> edit() async {
    final updated = await Navigator.push<FarmerPlot>(
      context,
      MaterialPageRoute(builder: (_) => PublishPlotScreen(existing: plot)),
    );
    if (updated != null && mounted) setState(() => plot = updated);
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
    final updated = await Navigator.of(context)
        .push<FarmerPlot>(MaterialPageRoute(builder: (_) => RequestExtensionScreen(plot: plot)));
    if (updated != null && mounted) setState(() => plot = updated);
  }

  void openVisitRequests(FarmerPlot live) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => VisitRequestsScreen(plotId: live.id, plotName: live.name),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(evidenceQueueProvider);
    ref.listen(farmerPlotsProvider, (previous, next) {
      final updated = next.value?.where((item) => item.id == plot.id).firstOrNull;
      if (updated != null && updated != plot) setState(() => plot = updated);
    });
    final live =
        ref.watch(farmerPlotsProvider).value?.where((item) => item.id == plot.id).firstOrNull ??
        plot;

    if (!live.isFunded) {
      final visits = (ref.watch(plotVisitsProvider).value ?? const <PlotVisit>[])
          .where((visit) => visit.plotId == live.id)
          .toList();
      final temperature = ref.watch(weatherAlertProvider(live)).value?.temperature;
      return _buildUnfunded(live, visits: visits, temperature: temperature);
    }

    final shown = ref.read(evidenceQueueProvider.notifier).withQueued(live);
    final l10n = AppLocalizations.of(context);
    return _page(
      title: plotTitle(live.name, es: es),
      children: [
        PlotPhoto(source: live.imageUri, description: live.name, height: 180),
        Padding(
          padding: const EdgeInsets.fromLTRB(19, 16, 19, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _FundedHero(plot: live),
              const SizedBox(height: 16),
              FarmerHarvestNotice(plot: live),
              const SizedBox(height: 16),
              CycleMilestonesCard(plot: shown),
              const SizedBox(height: 20),
              MuyuActionButton(
                label: l10n.plotRecordEvidence,
                color: MuyuColors.action,
                onTap: () => recordEvidence(),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: requestExtension,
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
              const SizedBox(height: 16),
              FarmerVisitsCard(plotId: live.id),
              const SizedBox(height: 20),
              MuyuActionButton(
                label: es ? 'Ver alerta climática' : 'View weather alert',
                color: MuyuColors.olive,
                onTap: () => Navigator.of(context)
                    .push<void>(MaterialPageRoute(builder: (_) => WeatherAlertScreen(plot: live))),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _page({required String title, required List<Widget> children}) => Scaffold(
    backgroundColor: MuyuColors.background,
    body: Column(
      children: [
        GreenTitleHeader(title: title, onBack: () => Navigator.pop(context)),
        Expanded(
          child: ListView(padding: EdgeInsets.zero, children: children),
        ),
      ],
    ),
  );

  Widget _buildUnfunded(
    FarmerPlot live, {
    required List<PlotVisit> visits,
    required double? temperature,
  }) {
    if (widget.fromHome) {
      return _page(
        title: live.name,
        children: _availableChildren(live, visits: visits, temperature: temperature),
      );
    }
    return _page(title: es ? 'Mi parcela' : 'My plot', children: _myPlotChildren(live));
  }

  /// Kotlin `AvailablePlotScreen`: plot listed from Home, not funded yet.
  List<Widget> _availableChildren(
    FarmerPlot live, {
    required List<PlotVisit> visits,
    required double? temperature,
  }) {
    final es = this.es;
    final latest = visits.where((visit) => !visit.isRejected).firstOrNull ?? visits.firstOrNull;
    final lastCompleted = visits.where((visit) => visit.isCompleted).firstOrNull;
    final hasOpenVisit = visits.any((visit) => visit.isRequested || visit.isConfirmed);
    final details = [
      live.crop,
      formatPlotArea(live.area),
      live.place,
    ].where((part) => part.trim().isNotEmpty && part != '—').join(' · ');

    return [
      PlotPhoto(source: live.imageUri, description: live.name, height: 239),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const PeruFlag(),
                const SizedBox(width: 6),
                Text(
                  es ? 'PERÚ' : 'PERU',
                  style: const TextStyle(fontFamily: MuyuFonts.urbanist, fontSize: 15),
                ),
                const Spacer(),
                const Icon(Icons.wb_cloudy_outlined, size: 30, color: MuyuColors.action),
                const SizedBox(width: 8),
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
            const SizedBox(height: 13),
            Text(
              '${live.name} · ${plotStatusLabel(live.status, es: es)}',
              style: const TextStyle(
                fontFamily: MuyuFonts.urbanist,
                fontWeight: FontWeight.w600,
                fontSize: 21,
                color: MuyuColors.forest,
              ),
            ),
            const SizedBox(height: 13),
            Text(details, style: _mutedText),
            if (live.ownerName.trim().isNotEmpty)
              Text(
                es ? 'Propietario: ${live.ownerName}' : 'Owner: ${live.ownerName}',
                style: _mutedText,
              ),
            const SizedBox(height: 13),
            _VisitStatusCard(es: es, latest: latest, lastCompleted: lastCompleted),
            if (lastCompleted != null) ...[
              const SizedBox(height: 13),
              MuyuActionButton(
                label: es ? 'Ver resultado de la visita' : 'View visit outcome',
                color: MuyuColors.action,
                onTap: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(builder: (_) => VisitOutcomeScreen(visit: lastCompleted)),
                ),
              ),
            ],
            const SizedBox(height: 13),
            MuyuActionButton(
              label: hasOpenVisit
                  ? (es ? 'Ver solicitudes de visita' : 'View visit requests')
                  : (es ? 'Coordinar nueva visita' : 'Arrange new visit'),
              color: MuyuColors.action,
              onTap: () => openVisitRequests(live),
            ),
            const SizedBox(height: 13),
            Text(
              es
                  ? 'Para una nueva visita, coordina la fecha y luego registra su resultado.'
                  : 'For a new visit, arrange the date and then record its outcome.',
              style: _mutedText,
            ),
          ],
        ),
      ),
    ];
  }

  /// Kotlin `MyPlotScreen`: plot opened from My plots, not funded yet.
  List<Widget> _myPlotChildren(FarmerPlot live) {
    final es = this.es;
    final l10n = AppLocalizations.of(context);
    final published = live.publishedAt.trim().isNotEmpty ? live.publishedAt : _todayLabel();
    final total = PlotFinance.parseAmount(live.amount);
    final steps = PlotFinance.disbursement(total);
    final labels = [
      l10n.publishPlanPlanting,
      l10n.publishPlanIrrigation,
      l10n.publishPlanFertilization,
      l10n.publishPlanHarvest,
    ];
    final harvest = live.harvestDate.trim().isEmpty ? '—' : live.harvestDate;
    final latitude = live.latitude;
    final longitude = live.longitude;
    final coords = latitude != null && longitude != null
        ? '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}'
        : null;
    final accuracy = (live.rawJson['accuracyMeters'] as num?)?.toInt();

    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              es ? 'Publicada · $published' : 'Published · $published',
              style: const TextStyle(
                fontFamily: MuyuFonts.urbanist,
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: Color(0xFFC56A16),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              clipBehavior: Clip.antiAlias,
              decoration: _cardDecoration(borderColor: MuyuColors.softGreen),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PlotPhoto(source: live.imageUri, description: live.name, height: 200),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          live.name,
                          style: const TextStyle(
                            fontFamily: MuyuFonts.urbanist,
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                            color: Colors.black,
                          ),
                        ),
                        const SizedBox(height: 4),
                        _StatusPill(label: plotStatusLabel(live.status, es: es)),
                        const SizedBox(height: 12),
                        _InfoLine(
                          icon: Icons.eco,
                          text: [
                            live.crop,
                            formatPlotArea(live.area),
                          ].where((part) => part.trim().isNotEmpty).join(' · '),
                        ),
                        const SizedBox(height: 8),
                        _InfoLine(icon: Icons.location_on, text: live.place),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _sectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    es
                        ? 'Plan solicitado · ${PlotFinance.formatAmount(total)}'
                        : 'Requested plan · ${PlotFinance.formatAmount(total)}',
                    style: const TextStyle(
                      fontFamily: MuyuFonts.urbanist,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (var index = 0; index < steps.length; index++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${labels[index]} · ${_percentOf(steps[index], total)} %',
                              style: _mutedText,
                            ),
                          ),
                          Text(
                            PlotFinance.formatAmount(steps[index]),
                            style: const TextStyle(
                              fontFamily: MuyuFonts.urbanist,
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                              color: Colors.black,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 6),
                  Text(
                    es
                        ? 'Total: 100 % · Cosecha estimada: $harvest'
                        : 'Total: 100 % · Estimated harvest: $harvest',
                    style: const TextStyle(fontSize: 13, color: Color(0x8C000000)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _sectionCard(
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
                      style: const TextStyle(fontSize: 13, color: Color(0x8C000000)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: MuyuColors.publishInfoBg,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    es ? 'En búsqueda de financiamiento' : 'Looking for financing',
                    style: const TextStyle(
                      fontFamily: MuyuFonts.urbanist,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: Color(0xFFC56A16),
                    ),
                  ),
                  Text(
                    es
                        ? '${live.ownerName} · Sin depósito Escrow. Ningún hito pagado; las visitas no reservan la parcela.'
                        : '${live.ownerName} · No escrow deposit. No milestone paid; visits do not reserve the plot.',
                    style: const TextStyle(fontSize: 13, color: Color(0xFF6B4A16)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            MuyuActionButton(
              label: l10n.publishEditPlot,
              color: MuyuColors.olive,
              onTap: () => edit(),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => openVisitRequests(live),
              child: Text(
                es ? 'Ver solicitudes de visita' : 'View visit requests',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: MuyuFonts.urbanist,
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                  color: MuyuColors.forest,
                ),
              ),
            ),
          ],
        ),
      ),
    ];
  }
}

const _mutedText = TextStyle(fontSize: 14, color: Color(0x8C000000));

BoxDecoration _cardDecoration({required Color borderColor}) => BoxDecoration(
  color: Colors.white,
  border: Border.all(color: borderColor),
  borderRadius: BorderRadius.circular(20),
);

Widget _sectionCard({required Widget child}) => Container(
  width: double.infinity,
  padding: const EdgeInsets.all(16),
  decoration: _cardDecoration(borderColor: MuyuColors.softGreen),
  child: child,
);

String _percentOf(double part, double total) =>
    total <= 0 ? '0.00' : (part / total * 100).toStringAsFixed(2);

String _todayLabel() {
  final now = DateTime.now();
  final day = now.day.toString().padLeft(2, '0');
  final month = now.month.toString().padLeft(2, '0');
  return '$day/$month/${now.year}';
}

String _whenLabel(PlotVisit visit) =>
    [visit.date, visit.time].where((part) => part.trim().isNotEmpty).join(', ');

/// Kotlin `VisitStatusCard` on `AvailablePlotScreen`.
class _VisitStatusCard extends StatelessWidget {
  const _VisitStatusCard({required this.es, required this.latest, required this.lastCompleted});

  final bool es;
  final PlotVisit? latest;
  final PlotVisit? lastCompleted;

  List<String> _lines() {
    final visit = latest;
    if (visit == null) {
      return [es ? 'Aún no hay visitas solicitadas' : 'No visit requests yet'];
    }
    if (visit.isRequested) {
      return [
        es ? 'Visita solicitada · ${_whenLabel(visit)}' : 'Visit requested · ${_whenLabel(visit)}',
        es ? 'Solicitada por ${visit.merchantName}' : 'Requested by ${visit.merchantName}',
      ];
    }
    if (visit.isConfirmed) {
      return [
        es ? 'Visita confirmada · ${_whenLabel(visit)}' : 'Visit confirmed · ${_whenLabel(visit)}',
        es ? 'Solicitada por ${visit.merchantName}' : 'Requested by ${visit.merchantName}',
      ];
    }
    if (visit.isCompleted) {
      return [
        es ? 'Visita realizada · ${visit.date}' : 'Visit completed · ${visit.date}',
        visit.reachedAgreement
            ? (es
                  ? 'Resultado de la visita: acuerdo registrado'
                  : 'Visit outcome: agreement recorded')
            : (es ? 'Resultado de la visita: sin acuerdo' : 'Visit outcome: no agreement'),
        if (visit.reachedAgreement && visit.agreedPrice.trim().isNotEmpty)
          es ? 'Precio acordado: S/ ${visit.agreedPrice}' : 'Agreed price: S/ ${visit.agreedPrice}',
      ];
    }
    return [
      es ? 'La última solicitud de visita fue rechazada' : 'The last visit request was declined',
    ];
  }

  @override
  Widget build(BuildContext context) {
    final financingAwaiting = lastCompleted?.reachedAgreement == true;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(borderColor: MuyuColors.forest),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            es ? 'Publicada · Aún sin financiamiento' : 'Listed · Not funded yet',
            style: const TextStyle(
              fontFamily: MuyuFonts.urbanist,
              fontWeight: FontWeight.w600,
              fontSize: 16,
              color: MuyuColors.forest,
            ),
          ),
          const SizedBox(height: 12),
          for (final line in _lines())
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(line, style: const TextStyle(fontSize: 16, color: Colors.black)),
            ),
          const SizedBox(height: 8),
          Text(
            es ? 'Depósito en escrow: pendiente' : 'Escrow deposit: pending',
            style: const TextStyle(fontSize: 16, color: Color(0x8C000000)),
          ),
          Text(
            financingAwaiting
                ? (es
                      ? 'Financiamiento: en espera de confirmación'
                      : 'Financing: awaiting confirmation')
                : (es ? 'Financiamiento: sin iniciar' : 'Financing: not started'),
            style: const TextStyle(fontSize: 16, color: Color(0x8C000000)),
          ),
          const SizedBox(height: 8),
          Text(
            es ? 'Un acuerdo de visita no confirma un depósito ni habilita desembolsos ni hitos.' : 'A visit agreement does not confirm a deposit or enable disbursements or milestones.',
            style: _mutedText,
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    height: 23,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: MuyuColors.approvedBg,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: MuyuColors.forest),
    ),
  );
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 18, color: const Color(0xFF4A7C1E)),
      const SizedBox(width: 8),
      Expanded(
        child: Text(text, style: const TextStyle(fontSize: 14, color: Color(0xFF555555))),
      ),
    ],
  );
}

/// "Parcela Esperanza" / "Esperanza plot", without repeating the word when the
/// farmer already named the plot "Parcela Esperanza".
@visibleForTesting
String plotTitle(String name, {required bool es}) {
  final word = es ? 'parcela' : 'plot';
  final lower = name.trim().toLowerCase();
  if (lower.startsWith('$word ') || lower.endsWith(' $word') || lower == word) return name.trim();
  return es ? 'Parcela ${name.trim()}' : '${name.trim()} plot';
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
        Row(
          children: [
            const PeruFlag(),
            const SizedBox(width: 6),
            Text(
              es ? 'PERÚ' : 'PERU',
              style: const TextStyle(
                fontFamily: MuyuFonts.urbanist,
                fontSize: 12,
                color: Color(0xFF555555),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          '${plotTitle(plot.name, es: es)} · $funded',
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
          '${plot.place} · ${PlotFinance.cycleLabel(plot.harvestDate, es: es)}',
          style: const TextStyle(fontSize: 16, color: Color(0x80000000)),
        ),
      ],
    );
  }
}
