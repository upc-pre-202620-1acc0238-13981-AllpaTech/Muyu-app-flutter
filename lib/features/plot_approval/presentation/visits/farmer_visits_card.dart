import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/designsystem/components/green_title_header.dart';
import '../../../../core/theme/muyu_colors.dart';
import '../../../../core/theme/muyu_theme.dart';
import '../../application/plot_visits_controller.dart';
import '../../domain/plot_visit.dart';
import 'visit_widgets.dart';

/// Visit requests for one of the farmer's plots, as Kotlin `VisitRequestsScreen`:
/// accept or decline a request, then record the outcome of a confirmed visit.
class FarmerVisitsCard extends ConsumerStatefulWidget {
  const FarmerVisitsCard({super.key, required this.plotId, this.embedded = true});
  final int plotId;
  final bool embedded;

  @override
  ConsumerState<FarmerVisitsCard> createState() => _FarmerVisitsCardState();
}

class _FarmerVisitsCardState extends ConsumerState<FarmerVisitsCard> {
  int? _busyId;
  String? _error;

  Future<void> _answer(PlotVisit visit, bool accepted) async {
    final es = Localizations.localeOf(context).languageCode == 'es';
    setState(() {
      _busyId = visit.id;
      _error = null;
    });
    try {
      await ref.read(plotVisitsProvider.notifier).answer(visit, accepted: accepted);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = visitError(error, es: es));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final es = Localizations.localeOf(context).languageCode == 'es';
    final state = ref.watch(plotVisitsProvider);
    final visits = (state.value ?? const <PlotVisit>[])
        .where((visit) => visit.plotId == widget.plotId)
        .toList();
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.embedded) ...[
          Text(es ? 'Solicitudes de visita' : 'Visit requests', style: MuyuTextStyles.bodyBold),
          const SizedBox(height: 8),
        ],
          if (state.isLoading && !state.hasValue)
            const Center(child: CircularProgressIndicator())
          else if (state.hasError && !state.hasValue)
            Row(
              children: [
                Expanded(
                  child: Text(
                    es ? 'No se pudieron cargar las visitas.' : 'Visits could not be loaded.',
                    style: const TextStyle(color: MuyuColors.mutedFooter),
                  ),
                ),
                TextButton(
                  onPressed: () => ref.invalidate(plotVisitsProvider),
                  child: Text(es ? 'Reintentar' : 'Retry'),
                ),
              ],
            )
          else if (visits.isEmpty)
            _VisitInfoCard(
              title: es ? 'Aún no hay solicitudes de visita' : 'No visit requests yet',
              body: es
                  ? 'Cuando un comerciante solicite visitar esta parcela, aparecerá aquí para que la aceptes.'
                  : 'When a merchant requests a visit to this plot, it will appear here so you can accept it.',
            )
          else
            for (final visit in visits) ...[
              _VisitRequestCard(
                visit: visit,
                busy: _busyId == visit.id,
                onAccept: () => _answer(visit, true),
                onDecline: () => _answer(visit, false),
                onRecordOutcome: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(builder: (_) => VisitOutcomeScreen(visit: visit)),
                ),
              ),
              const SizedBox(height: 16),
            ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(color: MuyuColors.errorBorder)),
          ],
        ],
    );
    if (!widget.embedded) return body;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: MuyuColors.forest),
        borderRadius: BorderRadius.circular(20),
      ),
      child: body,
    );
  }
}

class _VisitInfoCard extends StatelessWidget {
  const _VisitInfoCard({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: MuyuColors.softGreen),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontFamily: MuyuFonts.urbanist, fontWeight: FontWeight.w600, fontSize: 16, color: MuyuColors.forest)),
          const SizedBox(height: 8),
          Text(body, style: const TextStyle(fontFamily: MuyuFonts.urbanist, fontSize: 14, color: Color(0xFF555555))),
        ],
      ),
    );
  }
}

class _VisitRequestCard extends StatelessWidget {
  const _VisitRequestCard({
    required this.visit,
    required this.busy,
    required this.onAccept,
    required this.onDecline,
    required this.onRecordOutcome,
  });

  final PlotVisit visit;
  final bool busy;
  final VoidCallback onAccept;
  final VoidCallback onDecline;
  final VoidCallback onRecordOutcome;

  String _status(bool es) {
    if (visit.isCompleted && visit.reachedAgreement) return es ? 'Con acuerdo' : 'Agreement';
    if (visit.isCompleted) return es ? 'Sin acuerdo' : 'No agreement';
    if (visit.isConfirmed) return es ? 'Visita confirmada' : 'Visit confirmed';
    if (visit.isRejected) return es ? 'Rechazada' : 'Declined';
    return es ? 'En espera de confirmación' : 'Awaiting confirmation';
  }

  @override
  Widget build(BuildContext context) {
    final es = Localizations.localeOf(context).languageCode == 'es';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: MuyuColors.forest),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _status(es),
            style: const TextStyle(
              fontFamily: MuyuFonts.urbanist,
              fontWeight: FontWeight.w600,
              fontSize: 17,
              color: MuyuColors.forest,
            ),
          ),
          const SizedBox(height: 10),
          _VisitLine(es ? 'Financiador' : 'Funder', visit.merchantName),
          _VisitLine(es ? 'Fecha' : 'Date', visit.date),
          _VisitLine(es ? 'Hora' : 'Time', visit.time),
          _VisitLine(es ? 'Lugar' : 'Place', visit.plotPlace),
          if (visit.message.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(visit.message, style: const TextStyle(fontFamily: MuyuFonts.urbanist, fontSize: 14)),
          ],
          if (visit.isCompleted && visit.reachedAgreement && visit.agreedPrice.isNotEmpty)
            _VisitLine(
              es ? 'Precio acordado' : 'Agreed price',
              visit.agreedPrice.contains('S/') ? visit.agreedPrice : 'S/ ${visit.agreedPrice}',
            ),
          const SizedBox(height: 10),
          if (visit.isRequested)
            Row(
              children: [
                Expanded(
                  child: _VisitAction(
                    label: es ? 'Rechazar' : 'Decline',
                    filled: false,
                    enabled: !busy,
                    onTap: onDecline,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _VisitAction(
                    label: es ? 'Aceptar visita' : 'Accept visit',
                    filled: true,
                    enabled: !busy,
                    onTap: onAccept,
                  ),
                ),
              ],
            )
          else if (visit.isConfirmed || visit.isCompleted)
            _VisitAction(
              label: visit.isCompleted
                  ? (es ? 'Ver resultado' : 'View outcome')
                  : (es ? 'Registrar resultado' : 'Record outcome'),
              filled: true,
              enabled: !busy,
              onTap: onRecordOutcome,
            ),
        ],
      ),
    );
  }
}

class _VisitLine extends StatelessWidget {
  const _VisitLine(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Text(label, style: const TextStyle(fontFamily: MuyuFonts.urbanist, fontSize: 13, color: Colors.grey)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value.isEmpty ? '—' : value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontFamily: MuyuFonts.urbanist, fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _VisitAction extends StatelessWidget {
  const _VisitAction({
    required this.label,
    required this.filled,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool filled;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: filled ? MuyuColors.forest : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: MuyuColors.forest),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: SizedBox(
          height: 48,
          width: double.infinity,
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: MuyuFonts.urbanist,
                fontWeight: FontWeight.w600,
                color: filled ? Colors.white : MuyuColors.forest,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
/// The farmer records whether the visit ended in an agreement and at what price,
/// as Kotlin `VisitOutcomeScreen`.
class VisitOutcomeScreen extends ConsumerStatefulWidget {
  const VisitOutcomeScreen({super.key, required this.visit});
  final PlotVisit visit;

  @override
  ConsumerState<VisitOutcomeScreen> createState() => _VisitOutcomeScreenState();
}

class _VisitOutcomeScreenState extends ConsumerState<VisitOutcomeScreen> {
  bool? _agreement;
  final _price = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  bool get _ready =>
      !_saving && _agreement != null && (_agreement == false || _price.text.trim().isNotEmpty);

  Future<void> _save() async {
    final es = Localizations.localeOf(context).languageCode == 'es';
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(plotVisitsProvider.notifier)
          .recordOutcome(widget.visit, agreement: _agreement!, agreedPrice: _price.text);
      if (mounted) Navigator.of(context).pop();
    } on Exception catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = visitError(error, es: es);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final es = Localizations.localeOf(context).languageCode == 'es';
    final visit = widget.visit;
    return Scaffold(
      backgroundColor: MuyuColors.background,
      body: Column(
        children: [
          GreenTitleHeader(
            title: es ? 'Resultado de la visita' : 'Visit outcome',
            onBack: () => Navigator.pop(context),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(visit.plotName, style: MuyuTextStyles.bodyBold),
                const SizedBox(height: 4),
                Text(
                  '${visit.merchantName} · ${visit.date} · ${visit.time}',
                  style: const TextStyle(color: MuyuColors.mutedFooter),
                ),
                const SizedBox(height: 20),
                RadioGroup<bool>(
                  groupValue: _agreement,
                  onChanged: (value) {
                    if (!_saving) setState(() => _agreement = value);
                  },
                  child: Column(
                    children: [
                      RadioListTile<bool>(
                        value: true,
                        title: Text(es ? 'Llegamos a un acuerdo' : 'We reached an agreement'),
                        contentPadding: EdgeInsets.zero,
                      ),
                      RadioListTile<bool>(
                        value: false,
                        title: Text(es ? 'No hubo acuerdo' : 'No agreement'),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ],
                  ),
                ),
                if (_agreement == true) ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: _price,
                    enabled: !_saving,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: es ? 'Precio acordado' : 'Agreed price',
                      hintText: es ? 'Ej. S/ 1.20 por kg' : 'e.g. S/ 1.20 per kg',
                      filled: true,
                      fillColor: Colors.white,
                    ),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: const TextStyle(color: MuyuColors.errorBorder)),
                ],
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _ready ? _save : null,
                  child: _saving
                      ? const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : Text(es ? 'Guardar resultado' : 'Save outcome'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
