import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/designsystem/components/green_title_header.dart';
import '../../../core/designsystem/components/muyu_controls.dart';
import '../../../core/theme/muyu_colors.dart';
import '../../../core/theme/muyu_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../plot_approval/application/farmer_plots_controller.dart';
import '../../plot_approval/domain/farmer_plot.dart';
import '../../plot_approval/domain/plot_activity.dart';

/// Kotlin `RequestExtensionScreen` for the current milestone.
class RequestExtensionScreen extends ConsumerStatefulWidget {
  const RequestExtensionScreen({super.key, required this.plot});

  final FarmerPlot plot;

  @override
  ConsumerState<RequestExtensionScreen> createState() => _RequestExtensionScreenState();
}

class _RequestExtensionScreenState extends ConsumerState<RequestExtensionScreen> {
  DateTime? _date;
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? today.add(const Duration(days: 7)),
      firstDate: today,
      lastDate: DateTime(today.year + 3),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _send() async {
    final date = _date;
    final current = widget.plot.currentMilestone;
    if (date == null || current == null || _reason.text.trim().isEmpty) return;
    final updated = widget.plot.withMilestone(
      current.copyWith(
        extra: {
          'extensionDate': DateFormat('dd/MM/yy').format(date),
          'extensionReason': _reason.text.trim(),
        },
      ),
    );
    await ref.read(farmerPlotsProvider.notifier).updatePlot(updated);
    if (mounted) Navigator.pop(context, updated);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final es = Localizations.localeOf(context).languageCode == 'es';
    final current = widget.plot.currentMilestone;
    final milestoneTitle = current == null ? '—' : MilestoneState.title(current.key, es: es);
    final deadline = current?.raw['dueLabel'] as String? ?? current?.raw['extensionDate'] as String? ?? '—';
    final canSend = _date != null && _reason.text.trim().isNotEmpty;
    return Scaffold(
      backgroundColor: MuyuColors.background,
      body: Column(
        children: [
          GreenTitleHeader(title: l10n.extensionTitle, onBack: () => Navigator.pop(context)),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              children: [
                Container(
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
                        '$milestoneTitle · ${widget.plot.name}',
                        style: const TextStyle(
                          fontFamily: MuyuFonts.urbanist,
                          fontWeight: FontWeight.w700,
                          fontSize: 18,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l10n.extensionCurrent(deadline.toString().ifBlank('—')),
                        style: const TextStyle(color: Colors.grey, fontSize: 15),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  l10n.extensionNewDate,
                  style: const TextStyle(
                    fontFamily: MuyuFonts.urbanist,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 8),
                InkWell(
                  onTap: _pickDate,
                  child: Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    alignment: Alignment.centerLeft,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEDF8EE),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: MuyuColors.forest.withValues(alpha: 0.4)),
                    ),
                    child: Text(
                      _date == null ? l10n.extensionNewDate : DateFormat('dd/MM/yy').format(_date!),
                      style: TextStyle(
                        color: _date == null ? Colors.black38 : Colors.black,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  l10n.extensionReason,
                  style: const TextStyle(
                    fontFamily: MuyuFonts.urbanist,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  height: 110,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEDF8EE),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: TextField(
                    controller: _reason,
                    maxLines: null,
                    expands: true,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration.collapsed(
                      hintText: l10n.extensionReasonHint,
                      hintStyle: const TextStyle(color: Colors.grey, fontSize: 15),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                MuyuActionButton(
                  label: l10n.extensionSend,
                  color: MuyuColors.forest,
                  enabled: canSend,
                  onTap: canSend ? _send : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

extension on String {
  String ifBlank(String fallback) => trim().isEmpty ? fallback : this;
}
