import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';

import '../../../../core/contact/farmer_contact.dart';
import '../../../../core/designsystem/components/green_title_header.dart';
import '../../../../core/designsystem/components/merchant_bottom_bar.dart';
import '../../../../core/designsystem/components/muyu_controls.dart';
import '../../../../core/designsystem/components/plot_photo.dart';
import '../../../../core/location/plot_location_map.dart';
import '../../../../core/theme/muyu_colors.dart';
import '../../../../core/theme/muyu_theme.dart';
import '../../../labor_execution/application/milestone_evidence_service.dart';
import '../../../labor_execution/presentation/milestone_widgets.dart';
import '../../../plot_approval/domain/farmer_plot.dart';
import '../../../plot_approval/domain/farmer_plot_repository.dart';
import '../../../plot_approval/domain/plot_activity.dart';
import '../../../plot_approval/domain/plot_finance.dart';
import '../../../plot_approval/domain/plot_status_label.dart';
import '../harvest/harvest_delivery_screens.dart';

const _plotMatchMeters = 100.0;
const _cardOutline = Color(0xFFCAC4D0);
const _onSurface = Color(0xFF1D1B20);
const _onSurfaceVariant = Color(0xFF49454F);
const _warningText = Color(0xFF774308);
const _badgeFill = Color(0xFFFFF3E0);
const _badgeText = Color(0xFF9A5B00);
const _rejectRed = Color(0xFF9E2F2F);
const _muted = Color(0xFF4F5A50);

/// A funded plot as the merchant follows it: progress and the milestones
/// waiting for review, as Kotlin `MerchantPlotDetailScreen` for funded plots.
class MerchantFundedPlotScreen extends StatefulWidget {
  const MerchantFundedPlotScreen({super.key, required this.plot});
  final FarmerPlot plot;

  @override
  State<MerchantFundedPlotScreen> createState() => _MerchantFundedPlotScreenState();
}

class _MerchantFundedPlotScreenState extends State<MerchantFundedPlotScreen> {
  late FarmerPlot plot = widget.plot;

  Future<void> _review(MilestoneState milestone) async {
    final updated = await Navigator.of(context).push<FarmerPlot>(
      MaterialPageRoute(
        builder: (_) => MilestoneEvidenceReviewScreen(plot: plot, milestoneKey: milestone.key),
      ),
    );
    if (updated != null && mounted) setState(() => plot = updated);
  }

  @override
  Widget build(BuildContext context) {
    final es = Localizations.localeOf(context).languageCode == 'es';
    return Scaffold(
      backgroundColor: MuyuColors.background,
      body: Column(
        children: [
          GreenTitleHeader(title: plot.name, onBack: () => Navigator.pop(context)),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                PlotPhoto(source: plot.imageUri, description: plot.name, height: 239),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: MuyuColors.navBar,
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${plot.crop} · ${plot.area} · ${plot.place}',
                              style: const TextStyle(color: Colors.white),
                            ),
                            const SizedBox(height: 8),
                            Text(plot.amount, style: MuyuTextStyles.headerTitle),
                            const SizedBox(height: 12),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: LinearProgressIndicator(
                                value: plot.progress / 100,
                                minHeight: 8,
                                backgroundColor: Colors.white24,
                                color: MuyuColors.lime,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${es ? 'Etapa' : 'Stage'}: ${plotStageLabel(plot.stage, es: es)} · ${plot.progress}%',
                              style: const TextStyle(color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      MilestonePlanCard(
                        milestones: plot.milestoneStates,
                        actionLabel: (milestone) => milestone.isSubmitted
                            ? (es ? 'Revisar evidencia' : 'Review evidence')
                            : null,
                        onAction: _review,
                      ),
                      const SizedBox(height: 16),
                      HarvestDeliveryCard(
                        plot: plot,
                        onChanged: (updated) => setState(() => plot = updated),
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

/// Kotlin `MerchantMilestoneEvidenceScreen`.
class MilestoneEvidenceReviewScreen extends StatelessWidget {
  const MilestoneEvidenceReviewScreen({super.key, required this.plot, required this.milestoneKey});

  final FarmerPlot plot;
  final String milestoneKey;

  @override
  Widget build(BuildContext context) {
    final es = Localizations.localeOf(context).languageCode == 'es';
    final milestone = plot.milestone(milestoneKey);
    final title = MilestoneState.title(milestoneKey, es: es);
    final farmer = plot.ownerName.trim();
    final farmerFirst = farmer.contains(' ') ? farmer.split(' ').first : farmer;
    final sentAt = _submittedAt(milestone);
    final lat = milestone?.latitude;
    final lng = milestone?.longitude;
    final mapLat = lat ?? plot.latitude;
    final mapLng = lng ?? plot.longitude;
    final distance = (lat != null && lng != null && plot.latitude != null && plot.longitude != null)
        ? Geolocator.distanceBetween(lat, lng, plot.latitude!, plot.longitude!)
        : null;
    final locationOk =
        distance != null && distance <= _plotMatchMeters + (milestone?.accuracyMeters ?? 0);
    final gpsLabel = lat == null || lng == null
        ? (es ? 'GPS no registrado' : 'GPS not recorded')
        : locationOk
        ? (es ? 'GPS verificado' : 'GPS verified')
        : (es ? 'Fuera de la parcela' : 'Outside the plot');
    final canReview = milestone?.isSubmitted == true;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      backgroundColor: MuyuColors.background,
      body: Stack(
        children: [
          Column(
            children: [
              GreenTitleHeader(
                title: es ? 'Evidencia del hito' : 'Milestone evidence',
                onBack: () => Navigator.pop(context),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(21, 24, 21, merchantScrollBottomInset),
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: const TextStyle(
                                  fontFamily: MuyuFonts.urbanist,
                                  fontWeight: FontWeight.w500,
                                  fontSize: 16,
                                  color: _onSurface,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _sentSubtitle(plot.name, sentAt, es),
                                style: const TextStyle(fontSize: 12, color: _onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                        _StatusChip(milestone: milestone, es: es),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if ((milestone?.photoUri ?? '').isNotEmpty)
                      _EvidencePhotoTile(
                        uri: milestone!.photoUri,
                        caption: '$title · ${_shortDate(sentAt)}',
                        subTitle: '${_timeOnly(sentAt)} · $gpsLabel',
                      ),
                    const SizedBox(height: 16),
                    _EvidenceCard(
                      children: [
                        Text(
                          (es ? 'Verificación de ubicación' : 'Location verification').toUpperCase(),
                          style: _sectionTitle,
                        ),
                        if (mapLat != null && mapLng != null) ...[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: SizedBox(
                              height: 100,
                              child: PlotLocationMap(latitude: mapLat, longitude: mapLng),
                            ),
                          ),
                          Text(
                            distance == null
                                ? (es
                                      ? 'Ubicación de referencia de la parcela.'
                                      : 'Plot reference location only.')
                                : locationOk
                                ? (es
                                      ? 'Evidencia dentro de la parcela · ${distance.toStringAsFixed(1)} m'
                                      : 'Evidence within the plot · ${distance.toStringAsFixed(1)} m')
                                : (es
                                      ? 'Debes estar a menos de 100 m del GPS de la parcela para enviar con conexión.'
                                      : 'You must be within 100 m of the plot GPS to send while online.'),
                            style: const TextStyle(fontSize: 14, color: _onSurfaceVariant),
                          ),
                        ] else
                          Text(
                            es ? 'GPS no registrado' : 'GPS not recorded',
                            style: const TextStyle(fontSize: 14, color: _onSurfaceVariant),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _EvidenceCard(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                (es ? 'Datos verificados' : 'Verified data').toUpperCase(),
                                style: _sectionTitle,
                              ),
                            ),
                            if (locationOk)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                decoration: BoxDecoration(
                                  color: MuyuColors.approvedBg,
                                  borderRadius: BorderRadius.circular(100),
                                ),
                                child: Text(
                                  es ? 'Verificado' : 'Verified',
                                  style: const TextStyle(
                                    fontFamily: MuyuFonts.urbanist,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                    color: MuyuColors.coverText,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        _LabeledValue(
                          label: es ? 'Fecha y hora' : 'Date and time',
                          value: _longDateTime(sentAt),
                        ),
                        _LabeledValue(
                          label: es ? 'Clima' : 'Weather',
                          value: es ? 'No registrado' : 'Not recorded',
                        ),
                        if (lat != null && lng != null)
                          _LabeledValue(
                            label: es ? 'Coordenadas' : 'Coordinates',
                            value: formatCoordinates(lat, lng),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _EvidenceCard(
                      children: [
                        Text(
                          (es ? 'Nota del agricultor' : "Farmer's note").toUpperCase(),
                          style: _sectionTitle,
                        ),
                        Text(
                          (milestone?.notes.trim().isNotEmpty == true)
                              ? '"${milestone!.notes.trim()}"'
                              : '—',
                          style: TextStyle(
                            fontFamily: MuyuFonts.urbanist,
                            fontWeight: FontWeight.w300,
                            fontSize: 16,
                            color: Colors.black.withValues(alpha: 0.5),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _EvidenceCard(
                      children: [
                        Text(
                          (es ? 'Insumo usado' : 'Input used').toUpperCase(),
                          style: _sectionTitle,
                        ),
                        Text(
                          (milestone?.inputUsed.trim().isNotEmpty == true)
                              ? milestone!.inputUsed
                              : '—',
                          style: const TextStyle(
                            fontFamily: MuyuFonts.urbanist,
                            fontWeight: FontWeight.w500,
                            fontSize: 16,
                            color: _onSurface,
                          ),
                        ),
                        Text(
                          milestone?.amountApplied.trim().isNotEmpty == true
                              ? (es
                                    ? 'Cantidad aplicada: ${milestone!.amountApplied}'
                                    : 'Amount applied: ${milestone!.amountApplied}')
                              : '—',
                          style: const TextStyle(fontSize: 14, color: _onSurfaceVariant),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (farmerFirst.isNotEmpty)
                      MuyuActionButton(
                        label: es ? 'Contactar a $farmerFirst' : 'Contact $farmerFirst',
                        color: MuyuColors.action,
                        onTap: () => openFarmerContact(context, plot.ownerEmail),
                      ),
                    if (farmerFirst.isNotEmpty) const SizedBox(height: 12),
                    MuyuActionButton(
                      label: canReview
                          ? (es ? 'Revisar evidencia' : 'Review evidence')
                          : milestone?.isApproved == true
                          ? (es ? 'Hito ya aprobado' : 'Milestone already approved')
                          : (es
                                ? 'Esperando nuevo envío del agricultor'
                                : 'Waiting for the farmer to resubmit'),
                      color: MuyuColors.action,
                      enabled: canReview,
                      onTap: canReview
                          ? () async {
                              final updated = await Navigator.of(context).push<FarmerPlot>(
                                MaterialPageRoute(
                                  builder: (_) => MerchantApproveRejectScreen(
                                    plot: plot,
                                    milestoneKey: milestoneKey,
                                  ),
                                ),
                              );
                              if (updated != null && context.mounted) {
                                Navigator.of(context).pop(updated);
                              }
                            }
                          : null,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!keyboardOpen)
            Align(
              alignment: Alignment.bottomCenter,
              child: MerchantBottomBar(
                selectedTab: MerchantTab.myPlots,
                onTabSelected: (_) => Navigator.of(context).popUntil((route) => route.isFirst),
              ),
            ),
        ],
      ),
    );
  }
}

/// Kotlin `MerchantApproveRejectScreen` — not a dialog.
class MerchantApproveRejectScreen extends StatelessWidget {
  const MerchantApproveRejectScreen({super.key, required this.plot, required this.milestoneKey});

  final FarmerPlot plot;
  final String milestoneKey;

  @override
  Widget build(BuildContext context) {
    final es = Localizations.localeOf(context).languageCode == 'es';
    final title = MilestoneState.title(milestoneKey, es: es);
    final milestone = plot.milestone(milestoneKey);
    final sentAt = _submittedAt(milestone);
    final escrow = _escrowFor(plot, milestoneKey);
    final farmer = plot.ownerName.trim().isEmpty ? '—' : plot.ownerName.trim();
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      backgroundColor: MuyuColors.background,
      body: Stack(
        children: [
          Column(
            children: [
              GreenTitleHeader(
                title: es ? 'Aprobar o rechazar' : 'Approve or reject',
                onBack: () => Navigator.pop(context),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(24, 32, 24, merchantScrollBottomInset),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(color: MuyuColors.forest),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        children: [
                          MilestoneArtwork(milestoneKey: milestoneKey, size: 40),
                          const SizedBox(width: 24),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$title · ${plot.name}',
                                  style: const TextStyle(
                                    fontFamily: MuyuFonts.urbanist,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  farmer,
                                  style: const TextStyle(
                                    fontFamily: MuyuFonts.urbanist,
                                    fontWeight: FontWeight.w300,
                                    fontSize: 16,
                                    color: _muted,
                                  ),
                                ),
                                const SizedBox(height: 20),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: _badgeFill,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    sentAt == null
                                        ? (es
                                              ? '${plot.name} · Hora de envío no disponible'
                                              : '${plot.name} · Send time unavailable')
                                        : (es
                                              ? 'Evidencia ${_shortDate(sentAt)} · ${_timeOnly(sentAt)}'
                                              : 'Evidence ${_shortDate(sentAt)} · ${_timeOnly(sentAt)}'),
                                    style: const TextStyle(
                                      fontFamily: MuyuFonts.urbanist,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12,
                                      color: _badgeText,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    _DecisionCard(
                      title: es ? 'Aprobar' : 'Approve',
                      body: es
                          ? 'Libera SOLO ${escrow.release}. El saldo en depósito es ${escrow.balance} y quedará en ${escrow.after}.'
                          : 'Releases ONLY ${escrow.release}. Escrow balance is ${escrow.balance} and will become ${escrow.after}.',
                      border: MuyuColors.forest,
                      icon: Icons.check_circle,
                      iconColor: MuyuColors.forest,
                    ),
                    const SizedBox(height: 24),
                    _DecisionCard(
                      title: es ? 'Rechazar' : 'Reject',
                      body: es
                          ? 'Mantiene ${escrow.release} retenido. Requiere motivo y corrección para el siguiente paso.'
                          : 'Keeps ${escrow.release} held. Requires a reason and a correction for the next step.',
                      border: const Color(0xFFB84444),
                      icon: Icons.error_outline,
                      iconColor: const Color(0xFFB84444),
                    ),
                    const SizedBox(height: 24),
                    MuyuActionButton(
                      label: es ? 'Aprobar y liberar pago' : 'Approve and release payment',
                      color: MuyuColors.action,
                      onTap: () async {
                        final updated = await Navigator.of(context).push<FarmerPlot>(
                          MaterialPageRoute(
                            builder: (_) => MerchantConfirmApprovalScreen(
                              plot: plot,
                              milestoneKey: milestoneKey,
                            ),
                          ),
                        );
                        if (updated != null && context.mounted) Navigator.pop(context, updated);
                      },
                    ),
                    const SizedBox(height: 12),
                    MuyuActionButton(
                      label: es ? 'Rechazar y explicar motivo' : 'Reject and explain reason',
                      color: _rejectRed,
                      onTap: () async {
                        final updated = await Navigator.of(context).push<FarmerPlot>(
                          MaterialPageRoute(
                            builder: (_) => MerchantRejectionReasonScreen(
                              plot: plot,
                              milestoneKey: milestoneKey,
                            ),
                          ),
                        );
                        if (updated != null && context.mounted) Navigator.pop(context, updated);
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!keyboardOpen)
            Align(
              alignment: Alignment.bottomCenter,
              child: MerchantBottomBar(
                selectedTab: MerchantTab.myPlots,
                onTabSelected: (_) => Navigator.of(context).popUntil((route) => route.isFirst),
              ),
            ),
        ],
      ),
    );
  }
}

/// Kotlin `MerchantConfirmApprovalScreen`.
class MerchantConfirmApprovalScreen extends ConsumerStatefulWidget {
  const MerchantConfirmApprovalScreen({super.key, required this.plot, required this.milestoneKey});

  final FarmerPlot plot;
  final String milestoneKey;

  @override
  ConsumerState<MerchantConfirmApprovalScreen> createState() => _ConfirmApprovalState();
}

class _ConfirmApprovalState extends ConsumerState<MerchantConfirmApprovalScreen> {
  bool _sending = false;
  String? _error;

  @override
  Widget build(BuildContext context) {
    final es = Localizations.localeOf(context).languageCode == 'es';
    final title = MilestoneState.title(widget.milestoneKey, es: es);
    final milestone = widget.plot.milestone(widget.milestoneKey);
    final escrow = _escrowFor(widget.plot, widget.milestoneKey);
    final farmer = widget.plot.ownerName.trim().isEmpty
        ? '—'
        : widget.plot.ownerName.trim().split(' ').first;
    final sentAt = _submittedAt(milestone);
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      backgroundColor: MuyuColors.background,
      body: Stack(
        children: [
          Column(
            children: [
              GreenTitleHeader(
                title: es ? 'Confirmar aprobación' : 'Confirm approval',
                onBack: () => Navigator.pop(context),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, merchantScrollBottomInset),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: _badgeFill,
                          borderRadius: BorderRadius.circular(100),
                        ),
                        child: Text(
                          es ? '$title · En espera de revisión' : '$title · Awaiting review',
                          style: const TextStyle(
                            fontFamily: MuyuFonts.urbanist,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                            color: _warningText,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _EvidenceCard(
                      children: [
                        Text(
                          '$title · ${widget.plot.name}',
                          style: const TextStyle(
                            fontFamily: MuyuFonts.urbanist,
                            fontWeight: FontWeight.w600,
                            fontSize: 20,
                          ),
                        ),
                        if ((milestone?.photoUri ?? '').isNotEmpty)
                          EvidencePhoto(uri: milestone!.photoUri, height: 168),
                        _LabeledValue(
                          label: es ? 'Foto / enviada' : 'Photo / sent',
                          value: _longDateTime(sentAt),
                        ),
                        _LabeledValue(
                          label: es ? 'Insumo usado' : 'Input used',
                          value: milestone?.inputUsed.trim().isNotEmpty == true
                              ? milestone!.inputUsed
                              : '—',
                        ),
                        _LabeledValue(
                          label: es ? 'Dosis aplicada' : 'Application rate',
                          value: milestone?.amountApplied.trim().isNotEmpty == true
                              ? milestone!.amountApplied
                              : '—',
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _EvidenceCard(
                      children: [
                        Text(
                          es
                              ? 'Liberar a $farmer · Solo la cuota de ${escrow.release}'
                              : 'Release to $farmer · ${escrow.release} installment only',
                          style: const TextStyle(
                            fontFamily: MuyuFonts.urbanist,
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                        ),
                        _LabeledValue(
                          label: es ? 'Depósito antes' : 'Escrow before',
                          value: escrow.balance,
                        ),
                        _LabeledValue(
                          label: es ? 'Depósito después' : 'Escrow after',
                          value: escrow.after,
                        ),
                        _LabeledValue(
                          label: es ? 'Contrato completo' : 'Full contract',
                          value: PlotFinance.displayAmount(widget.plot.amount),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      es
                          ? 'Esta acción es irreversible. El monto se liberará de inmediato del depósito.'
                          : 'This action cannot be undone. The amount will be released from escrow immediately.',
                      style: const TextStyle(fontSize: 13, color: _warningText),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(_error!, style: const TextStyle(color: MuyuColors.errorBorder)),
                    ],
                    const SizedBox(height: 20),
                    MuyuActionButton(
                      label: es
                          ? 'Aprobar y liberar ${escrow.release}'
                          : 'Approve and release ${escrow.release}',
                      color: MuyuColors.action,
                      enabled: !_sending,
                      onTap: _sending ? null : () => _submit(approved: true),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: _sending ? null : () => Navigator.pop(context),
                      child: Text(
                        es ? 'Volver a la revisión de evidencia' : 'Back to evidence review',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: MuyuFonts.urbanist,
                          fontWeight: FontWeight.w600,
                          color: MuyuColors.olive,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!keyboardOpen)
            Align(
              alignment: Alignment.bottomCenter,
              child: MerchantBottomBar(
                selectedTab: MerchantTab.myPlots,
                onTabSelected: (_) => Navigator.of(context).popUntil((route) => route.isFirst),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _submit({required bool approved, String reason = ''}) async {
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final updated = await ref
          .read(milestoneEvidenceServiceProvider)
          .review(
            plot: widget.plot,
            milestoneKey: widget.milestoneKey,
            approved: approved,
            reason: reason,
          );
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => MerchantMilestoneApprovedScreen(
            plot: updated,
            milestoneKey: widget.milestoneKey,
          ),
        ),
      );
      if (mounted) Navigator.pop(context, updated);
    } on PlotException catch (error) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = error.failure == PlotFailure.network
            ? 'Sin conexión. Inténtalo de nuevo.'
            : 'No se pudo guardar la revisión.';
      });
    }
  }
}

/// Kotlin `MerchantRejectionReasonScreen`.
class MerchantRejectionReasonScreen extends ConsumerStatefulWidget {
  const MerchantRejectionReasonScreen({super.key, required this.plot, required this.milestoneKey});

  final FarmerPlot plot;
  final String milestoneKey;

  @override
  ConsumerState<MerchantRejectionReasonScreen> createState() => _RejectReasonState();
}

class _RejectReasonState extends ConsumerState<MerchantRejectionReasonScreen> {
  int? _choice;
  final _comment = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final es = Localizations.localeOf(context).languageCode == 'es';
    final title = MilestoneState.title(widget.milestoneKey, es: es);
    final options = [
      es ? 'La foto no muestra el trabajo con claridad' : 'The photo does not clearly show the work',
      es
          ? 'El insumo o la cantidad no coinciden con el plan'
          : 'The input or amount does not match the plan',
      es ? 'Otro motivo' : 'Other reason',
    ];
    final canSend = _choice != null && _comment.text.trim().isNotEmpty && !_sending;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      backgroundColor: MuyuColors.background,
      body: Stack(
        children: [
          Column(
            children: [
              GreenTitleHeader(
                title: es ? 'Motivo del rechazo' : 'Rejection reason',
                onBack: () => Navigator.pop(context),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, merchantScrollBottomInset),
                  children: [
                    Text(
                      es
                          ? '$title · ${widget.plot.name}'
                          : '$title · ${widget.plot.name}',
                      style: const TextStyle(
                        fontFamily: MuyuFonts.urbanist,
                        fontWeight: FontWeight.w600,
                        fontSize: 20,
                      ),
                    ),
                    const SizedBox(height: 16),
                    RadioGroup<int>(
                      groupValue: _choice,
                      onChanged: (value) => setState(() => _choice = value),
                      child: Column(
                        children: [
                          for (final (index, text) in options.indexed)
                            RadioListTile<int>(
                              value: index,
                              title: Text(text),
                              contentPadding: EdgeInsets.zero,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      es ? 'Qué debe corregir el agricultor' : 'What the farmer should correct',
                      style: const TextStyle(
                        fontFamily: MuyuFonts.urbanist,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _comment,
                      maxLines: 4,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: es
                            ? 'Describe la corrección'
                            : 'Describe the correction',
                        filled: true,
                        fillColor: const Color(0xFFEDF8EE),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(20)),
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(_error!, style: const TextStyle(color: MuyuColors.errorBorder)),
                    ],
                    const SizedBox(height: 20),
                    MuyuActionButton(
                      label: es ? 'Enviar al agricultor' : 'Send to the farmer',
                      color: _rejectRed,
                      enabled: canSend,
                      onTap: canSend ? _submit : null,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!keyboardOpen)
            Align(
              alignment: Alignment.bottomCenter,
              child: MerchantBottomBar(
                selectedTab: MerchantTab.myPlots,
                onTabSelected: (_) => Navigator.of(context).popUntil((route) => route.isFirst),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    final es = Localizations.localeOf(context).languageCode == 'es';
    final options = [
      es ? 'La foto no muestra el trabajo con claridad' : 'The photo does not clearly show the work',
      es
          ? 'El insumo o la cantidad no coinciden con el plan'
          : 'The input or amount does not match the plan',
    ];
    final reason = _choice == null
        ? _comment.text.trim()
        : _choice! < options.length
        ? '${options[_choice!]}. ${_comment.text.trim()}'
        : _comment.text.trim();
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final updated = await ref
          .read(milestoneEvidenceServiceProvider)
          .review(
            plot: widget.plot,
            milestoneKey: widget.milestoneKey,
            approved: false,
            reason: reason,
          );
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => MerchantReviewOutcomeScreen(
            plot: updated,
            milestoneKey: widget.milestoneKey,
            reason: reason,
            correction: _comment.text.trim(),
          ),
        ),
      );
      if (mounted) Navigator.pop(context, updated);
    } on PlotException {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = es ? 'No se pudo guardar la revisión.' : 'The review could not be saved.';
      });
    }
  }
}

/// Kotlin `MerchantMilestoneApprovedScreen`.
class MerchantMilestoneApprovedScreen extends StatelessWidget {
  const MerchantMilestoneApprovedScreen({
    super.key,
    required this.plot,
    required this.milestoneKey,
  });

  final FarmerPlot plot;
  final String milestoneKey;

  @override
  Widget build(BuildContext context) {
    final es = Localizations.localeOf(context).languageCode == 'es';
    final title = MilestoneState.title(milestoneKey, es: es);
    final farmer = plot.ownerName.trim().isEmpty ? '—' : plot.ownerName.trim();
    final first = farmer.split(' ').first;
    final escrow = _escrowFor(plot, milestoneKey);
    final totals = _escrowTotals(plot);
    final when = _longDateTime(DateTime.now());
    final txn = 'MYU-${plot.id}-$milestoneKey';
    return _OutcomeScaffold(
      title: es ? 'Hito aprobado' : 'Milestone approved',
      onBack: () => Navigator.pop(context),
      children: [
        Text(when, style: const TextStyle(fontSize: 14, color: _warningText)),
        const SizedBox(height: 16),
        const _CircleMark(color: Color(0xFFD7F5DE), icon: Icons.check, iconColor: MuyuColors.forest),
        const SizedBox(height: 16),
        Text(
          es ? '$title aprobada' : '$title approved',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: MuyuFonts.urbanist,
            fontWeight: FontWeight.w600,
            fontSize: 22,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          es ? 'Se liberó ${escrow.release} a $farmer' : '${escrow.release} released to $farmer',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, color: _muted),
        ),
        const SizedBox(height: 12),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: MuyuColors.approvedBg,
              borderRadius: BorderRadius.circular(100),
            ),
            child: Text(
              es ? 'Aprobado' : 'Approved',
              style: const TextStyle(
                fontFamily: MuyuFonts.urbanist,
                fontWeight: FontWeight.w600,
                fontSize: 12,
                color: MuyuColors.forest,
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        _SoftCard(
          children: [
            Text(es ? 'Comprobante de muestra' : 'Sample receipt', style: _cardTitle),
            _SoftRow(es ? 'Parcela' : 'Plot', '${plot.name} · ${es ? 'Financiada' : 'Funded'}'),
            _SoftRow(es ? 'Transacción' : 'Transaction', txn),
            _SoftRow(es ? 'Verificado' : 'Verified', when),
            Text(
              es ? 'Se notificó a $first.' : '$first was notified.',
              style: const TextStyle(fontSize: 12, color: _muted),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _SoftCard(
          children: [
            Text(es ? 'Estado financiero' : 'Financial status', style: _cardTitle),
            _SoftRow(es ? 'Hitos aprobados' : 'Approved milestones', '${totals.approved}/${totals.total}'),
            _SoftRow(es ? 'Total liberado' : 'Total released', totals.released),
            _SoftRow(es ? 'Saldo en depósito' : 'Escrow balance', totals.remaining),
            Text(
              es
                  ? 'Depósito ${totals.contract} · ${plot.publishedAt}'
                  : 'Deposit ${totals.contract} · ${plot.publishedAt}',
              style: const TextStyle(fontSize: 12, color: _muted),
            ),
          ],
        ),
        const SizedBox(height: 20),
        MuyuActionButton(
          label: es ? 'Ver parcela' : 'View plot',
          color: MuyuColors.navBar,
          onTap: () => Navigator.pop(context),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            foregroundColor: Colors.black,
            side: const BorderSide(color: Colors.black),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          ),
          child: Text(es ? 'Ver comprobante' : 'View receipt'),
        ),
      ],
    );
  }
}

/// Kotlin `MerchantReviewOutcomeScreen`.
class MerchantReviewOutcomeScreen extends StatelessWidget {
  const MerchantReviewOutcomeScreen({
    super.key,
    required this.plot,
    required this.milestoneKey,
    required this.reason,
    required this.correction,
  });

  final FarmerPlot plot;
  final String milestoneKey;
  final String reason;
  final String correction;

  @override
  Widget build(BuildContext context) {
    final es = Localizations.localeOf(context).languageCode == 'es';
    final title = MilestoneState.title(milestoneKey, es: es);
    final first = plot.ownerName.trim().isEmpty
        ? '—'
        : plot.ownerName.trim().split(' ').first;
    final escrow = _escrowFor(plot, milestoneKey);
    final totals = _escrowTotals(plot);
    final when = _longDateTime(DateTime.now());
    return _OutcomeScaffold(
      title: es ? 'Resultado de la revisión' : 'Review outcome',
      onBack: () => Navigator.pop(context),
      children: [
        Text(when, style: const TextStyle(fontSize: 14, color: _warningText)),
        const SizedBox(height: 16),
        const _CircleMark(
          color: Color(0xFFFDECEC),
          icon: Icons.close,
          iconColor: _rejectRed,
        ),
        const SizedBox(height: 16),
        Text(
          es ? '$title rechazada' : '$title rejected',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: MuyuFonts.urbanist,
            fontWeight: FontWeight.w600,
            fontSize: 22,
            color: Color(0xFF7A2A2A),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          es ? 'Se notificó a $first.' : '$first was notified.',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, color: _muted),
        ),
        const SizedBox(height: 12),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: _badgeFill,
              borderRadius: BorderRadius.circular(100),
            ),
            child: Text(
              es ? 'Corrección solicitada' : 'Correction requested',
              style: const TextStyle(
                fontFamily: MuyuFonts.urbanist,
                fontWeight: FontWeight.w600,
                fontSize: 12,
                color: _warningText,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFFDECEC),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                es ? 'Motivo enviado a $first' : 'Reason sent to $first',
                style: const TextStyle(
                  fontFamily: MuyuFonts.urbanist,
                  fontWeight: FontWeight.w600,
                  color: _rejectRed,
                ),
              ),
              const SizedBox(height: 8),
              Text(reason, style: const TextStyle(color: Color(0xFF7A2A2A), height: 1.4)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _SoftCard(
          children: [
            Text(es ? 'Seguimiento' : 'Follow-up', style: _cardTitle),
            Text(correction),
            _SoftRow(es ? 'Cuota retenida' : 'Installment held', escrow.release),
            Text(
              es
                  ? 'Revisaremos de nuevo cuando $first envíe la evidencia.'
                  : 'We will review again when $first submits evidence.',
              style: const TextStyle(fontSize: 12, color: _muted),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _SoftCard(
          children: [
            Text(es ? 'Estado financiero' : 'Financial status', style: _cardTitle),
            _SoftRow(es ? 'Hitos aprobados' : 'Approved milestones', '${totals.approved}/${totals.total}'),
            _SoftRow(es ? 'Total liberado' : 'Total released', totals.released),
            _SoftRow(es ? 'Saldo en depósito' : 'Escrow balance', totals.remaining),
          ],
        ),
        const SizedBox(height: 20),
        MuyuActionButton(
          label: es ? 'Ver hito' : 'View milestone',
          color: MuyuColors.navBar,
          onTap: () => Navigator.pop(context),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            foregroundColor: Colors.black,
            side: const BorderSide(color: Colors.black),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          ),
          child: Text(es ? 'Volver a la parcela' : 'Back to the plot'),
        ),
      ],
    );
  }
}

class _OutcomeScaffold extends StatelessWidget {
  const _OutcomeScaffold({required this.title, required this.onBack, required this.children});

  final String title;
  final VoidCallback onBack;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      backgroundColor: MuyuColors.background,
      body: Stack(
        children: [
          Column(
            children: [
              GreenTitleHeader(title: title, onBack: onBack),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, merchantScrollBottomInset),
                  children: children,
                ),
              ),
            ],
          ),
          if (!keyboardOpen)
            Align(
              alignment: Alignment.bottomCenter,
              child: MerchantBottomBar(
                selectedTab: MerchantTab.myPlots,
                onTabSelected: (_) => Navigator.of(context).popUntil((route) => route.isFirst),
              ),
            ),
        ],
      ),
    );
  }
}

class _CircleMark extends StatelessWidget {
  const _CircleMark({required this.color, required this.icon, required this.iconColor});

  final Color color;
  final IconData icon;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 72,
        height: 72,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: Icon(icon, size: 36, color: iconColor),
      ),
    );
  }
}

class _SoftCard extends StatelessWidget {
  const _SoftCard({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE6E1E5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _SoftRow extends StatelessWidget {
  const _SoftRow(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(label, style: const TextStyle(color: _muted))),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    );
  }
}

const _cardTitle = TextStyle(
  fontFamily: MuyuFonts.urbanist,
  fontWeight: FontWeight.w600,
  fontSize: 16,
);

class _EvidencePhotoTile extends StatelessWidget {
  const _EvidencePhotoTile({required this.uri, required this.caption, required this.subTitle});

  final String uri;
  final String caption;
  final String subTitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: () {
            showDialog<void>(
              context: context,
              builder: (dialogContext) => Dialog(
                backgroundColor: Colors.black,
                insetPadding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    EvidencePhoto(uri: uri, height: 360),
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('Cerrar', style: TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
              ),
            );
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Stack(
              children: [
                EvidencePhoto(uri: uri, height: 128),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.25)),
                    child: Align(
                      alignment: Alignment.bottomLeft,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          caption,
                          style: const TextStyle(
                            fontFamily: MuyuFonts.urbanist,
                            fontWeight: FontWeight.w500,
                            fontSize: 14,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(subTitle, style: const TextStyle(fontSize: 12, color: _onSurfaceVariant)),
      ],
    );
  }
}

class _EvidenceCard extends StatelessWidget {
  const _EvidenceCard({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _cardOutline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          children[i],
        ],
      ]),
    );
  }
}

class _DecisionCard extends StatelessWidget {
  const _DecisionCard({
    required this.title,
    required this.body,
    required this.border,
    required this.icon,
    required this.iconColor,
  });

  final String title;
  final String body;
  final Color border;
  final IconData icon;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: iconColor),
              const SizedBox(width: 12),
              Text(
                title,
                style: const TextStyle(
                  fontFamily: MuyuFonts.urbanist,
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            body,
            style: TextStyle(
              fontFamily: MuyuFonts.urbanist,
              fontWeight: FontWeight.w300,
              fontSize: 16,
              color: Colors.black.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.milestone, required this.es});
  final MilestoneState? milestone;
  final bool es;

  @override
  Widget build(BuildContext context) {
    final approved = milestone?.isApproved == true;
    final correction = milestone?.needsCorrection == true;
    final label = approved
        ? (es ? 'Aprobado' : 'Approved')
        : correction
        ? (es ? 'Necesita corrección' : 'Needs correction')
        : (es ? 'Por revisar' : 'To review');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: approved ? MuyuColors.approvedBg : MuyuColors.pendingBackground,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: MuyuFonts.urbanist,
          fontWeight: FontWeight.w600,
          fontSize: 12,
          color: approved ? MuyuColors.coverText : _warningText,
        ),
      ),
    );
  }
}

class _LabeledValue extends StatelessWidget {
  const _LabeledValue({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: _onSurfaceVariant)),
        Text(
          value,
          style: const TextStyle(
            fontFamily: MuyuFonts.urbanist,
            fontWeight: FontWeight.w500,
            fontSize: 16,
            color: _onSurface,
          ),
        ),
      ],
    );
  }
}

const _sectionTitle = TextStyle(
  fontFamily: MuyuFonts.urbanist,
  fontWeight: FontWeight.w700,
  fontSize: 12,
  letterSpacing: 0.4,
  color: _onSurfaceVariant,
);

({int approved, int total, String released, String remaining, String contract}) _escrowTotals(
  FarmerPlot plot,
) {
  final total = PlotFinance.parseAmount(plot.amount);
  final steps = PlotFinance.disbursement(total);
  var released = 0.0;
  var approved = 0;
  for (var i = 0; i < MilestoneState.planKeys.length; i++) {
    if (plot.milestone(MilestoneState.planKeys[i])?.isApproved == true) {
      approved++;
      released += steps[i];
    }
  }
  return (
    approved: approved,
    total: MilestoneState.planKeys.length,
    released: PlotFinance.formatAmount(released),
    remaining: PlotFinance.formatAmount((total - released).clamp(0, total).toDouble()),
    contract: PlotFinance.displayAmount(plot.amount),
  );
}

({String release, String balance, String after}) _escrowFor(FarmerPlot plot, String key) {
  final total = PlotFinance.parseAmount(plot.amount);
  final steps = PlotFinance.disbursement(total);
  var released = 0.0;
  for (var i = 0; i < MilestoneState.planKeys.length; i++) {
    final state = plot.milestoneStates.where((item) => item.key == MilestoneState.planKeys[i]).firstOrNull;
    if (state?.isApproved == true) released += steps[i];
  }
  final index = MilestoneState.planKeys.indexOf(key).clamp(0, 3);
  final release = steps[index];
  final already = plot.milestone(key)?.isApproved == true;
  final balance = (total - released).clamp(0, total).toDouble();
  final after = already ? balance : (balance - release).clamp(0, total).toDouble();
  return (
    release: PlotFinance.formatAmount(release),
    balance: PlotFinance.formatAmount(balance),
    after: PlotFinance.formatAmount(after),
  );
}

DateTime? _submittedAt(MilestoneState? milestone) {
  final millis = milestone?.raw['submittedAtMillis'];
  if (millis is num && millis > 0) {
    return DateTime.fromMillisecondsSinceEpoch(millis.toInt());
  }
  final recorded = milestone?.recordedAt.trim() ?? '';
  if (recorded.isEmpty) return null;
  return DateTime.tryParse(recorded);
}

String _shortDate(DateTime? value) {
  if (value == null) return '—';
  return DateFormat('d MMM').format(value);
}

String _timeOnly(DateTime? value) {
  if (value == null) return '—';
  return DateFormat('HH:mm').format(value);
}

String _longDateTime(DateTime? value) {
  if (value == null) return '—';
  return DateFormat('d MMM yyyy, HH:mm').format(value);
}

String _sentSubtitle(String plotName, DateTime? sentAt, bool es) {
  if (sentAt == null) {
    return es ? '$plotName · Hora de envío no disponible' : '$plotName · Send time unavailable';
  }
  final now = DateTime.now();
  final sameDay = sentAt.year == now.year && sentAt.month == now.month && sentAt.day == now.day;
  if (sameDay) {
    return es
        ? '$plotName · Enviado hoy a las ${_timeOnly(sentAt)}'
        : '$plotName · Sent today at ${_timeOnly(sentAt)}';
  }
  return es
      ? '$plotName · Enviado ${_shortDate(sentAt)} a las ${_timeOnly(sentAt)}'
      : '$plotName · Sent ${_shortDate(sentAt)} at ${_timeOnly(sentAt)}';
}
