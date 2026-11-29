import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/designsystem/components/farmer_bottom_bar.dart';
import '../../../core/designsystem/components/green_title_header.dart';
import '../../../core/designsystem/components/muyu_controls.dart';
import '../../../core/designsystem/components/rounded_frame.dart';
import '../../../core/theme/muyu_colors.dart';
import '../../../core/theme/muyu_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../plot_approval/domain/farmer_plot.dart';
import '../../plot_approval/domain/farmer_plot_repository.dart';
import '../../plot_approval/domain/plot_activity.dart';
import '../../plot_approval/domain/plot_finance.dart';
import '../application/milestone_evidence_service.dart';
import 'milestone_widgets.dart';

/// Farmer evidence form matching Kotlin `RecordEvidenceScreen`.
class RecordEvidenceScreen extends ConsumerStatefulWidget {
  const RecordEvidenceScreen({super.key, required this.plot, required this.milestoneKey});

  final FarmerPlot plot;
  final String milestoneKey;

  @override
  ConsumerState<RecordEvidenceScreen> createState() => _RecordEvidenceScreenState();
}

class _RecordEvidenceScreenState extends ConsumerState<RecordEvidenceScreen> {
  late final TextEditingController _amount;
  late final TextEditingController _notes;
  late final TextEditingController _input;
  String _photo = '';
  EvidenceLocation? _location;
  LocationFailure? _locationFailure;
  bool _locating = false;
  bool _sending = false;
  String? _error;

  MilestoneState? get _milestone => widget.plot.milestone(widget.milestoneKey);

  @override
  void initState() {
    super.initState();
    final existing = _milestone;
    _photo = existing?.photoUri ?? '';
    _input = TextEditingController(text: existing?.inputUsed ?? '');
    _amount = TextEditingController(text: existing?.amountApplied ?? '');
    _notes = TextEditingController(text: existing?.notes ?? '');
    if (existing?.latitude != null && existing?.longitude != null) {
      _location = EvidenceLocation(
        latitude: existing!.latitude!,
        longitude: existing.longitude!,
        accuracyMeters: existing.accuracyMeters ?? 0,
      );
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _notes.dispose();
    _input.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    setState(() {
      _locating = true;
      _locationFailure = null;
    });
    try {
      final location = await ref.read(evidenceLocatorProvider)();
      if (mounted) setState(() => _location = location);
    } on EvidenceLocationException catch (error) {
      if (mounted) setState(() => _locationFailure = error.failure);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _pick(ImageSource source) async {
    final photo = await ref.read(evidencePhotoPickerProvider)(source);
    if (photo == null || !mounted) return;
    setState(() => _photo = photo);
    await _locate();
  }

  bool get _ready =>
      _photo.isNotEmpty &&
      _input.text.trim().isNotEmpty &&
      _amount.text.trim().isNotEmpty &&
      _location != null &&
      !_locating &&
      !_sending;

  Future<void> _send() async {
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(milestoneEvidenceServiceProvider)
          .submitEvidence(
            plot: widget.plot,
            milestoneKey: widget.milestoneKey,
            photoUri: _photo,
            inputUsed: _input.text.trim(),
            amountApplied: _amount.text,
            notes: _notes.text,
            location: _location!,
          );
      if (mounted) Navigator.of(context).pop(result);
    } on PlotException catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _sending = false;
        _error = switch (error.failure) {
          PlotFailure.network => l10n.loginNetworkError,
          PlotFailure.sessionExpired => l10n.loginInvalid,
          PlotFailure.rejected => l10n.loginInvalid,
        };
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final es = Localizations.localeOf(context).languageCode == 'es';
    final key = widget.milestoneKey;
    final milestone = _milestone;
    const fieldFill = Color(0xFFEDF8EE);
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final crop = widget.plot.crop.trim();
    final cropLabel = crop.isEmpty ? crop : crop[0].toUpperCase() + crop.substring(1);
    return Scaffold(
      backgroundColor: MuyuColors.background,
      body: Stack(
        children: [
          Column(
            children: [
          GreenTitleHeader(
            title: l10n.evidenceRecordTitle,
            onBack: () => Navigator.pop(context),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                l10n.syncConnectedChip,
                style: const TextStyle(
                  fontFamily: MuyuFonts.urbanist,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: Color(0xFF424242),
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, farmerScrollBottomInset),
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        '${widget.plot.name}\n$cropLabel',
                        style: const TextStyle(
                          fontFamily: MuyuFonts.urbanist,
                          fontSize: 15,
                          color: Color(0x99000000),
                        ),
                      ),
                    ),
                    Text(
                      l10n.evidenceSeason(PlotFinance.seasonYear(widget.plot.harvestDate)),
                      style: const TextStyle(
                        fontFamily: MuyuFonts.urbanist,
                        fontSize: 15,
                        color: Color(0x99000000),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: MuyuColors.forest),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      MilestoneArtwork(milestoneKey: key, size: 36, catalog: true),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              MilestoneState.title(key, es: es),
                              style: const TextStyle(
                                fontFamily: MuyuFonts.urbanist,
                                fontWeight: FontWeight.w700,
                                fontSize: 18,
                              ),
                            ),
                            Text(
                              MilestoneState.hint(key, es: es),
                              style: const TextStyle(fontSize: 13, color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFDE8D7),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          l10n.plotStatusPendingMilestone,
                          style: const TextStyle(
                            fontFamily: MuyuFonts.urbanist,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: Color(0xFFC85A17),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (milestone != null &&
                    milestone.needsCorrection &&
                    milestone.reviewComment.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _LocationCard(
                    title: l10n.plotNeedsCorrection,
                    body: milestone.reviewComment,
                    background: MuyuColors.dangerBackground,
                    color: MuyuColors.dangerMessage,
                  ),
                ],
                const SizedBox(height: 16),
                DashedRoundedBorder(
                  radius: 20,
                  color: const Color(0xFF8FBF7A),
                  strokeWidth: 2,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: MuyuColors.addPhoto,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      children: [
                        if (_photo.isNotEmpty) ...[
                          EvidencePhoto(uri: _photo, height: 160),
                          const SizedBox(height: 12),
                        ] else ...[
                          const Icon(Icons.photo_camera_outlined, size: 48, color: MuyuColors.forest),
                          const SizedBox(height: 8),
                          Text(
                            l10n.evidenceAddPhoto,
                            style: const TextStyle(
                              fontFamily: MuyuFonts.urbanist,
                              fontWeight: FontWeight.w700,
                              fontSize: 17,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            l10n.evidencePhotoTypesMax,
                            style: const TextStyle(fontSize: 13, color: Colors.grey),
                          ),
                          const SizedBox(height: 16),
                        ],
                        _PhotoAction(
                          label: l10n.evidenceTakePhoto,
                          filled: true,
                          onTap: _sending ? null : () => _pick(ImageSource.camera),
                        ),
                        const SizedBox(height: 10),
                        _PhotoAction(
                          label: l10n.evidenceOpenGallery,
                          filled: false,
                          onTap: _sending ? null : () => _pick(ImageSource.gallery),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCEBFA),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.location_on_outlined, color: Color(0xFF2B5876), size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l10n.evidencePhotoGps,
                          style: const TextStyle(
                            fontFamily: MuyuFonts.urbanist,
                            fontSize: 13,
                            color: Color(0xFF2B5876),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: MuyuColors.forest.withValues(alpha: 0.8)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _FieldLabel(l10n.evidenceInputUsed),
                      _EvidenceField(
                        controller: _input,
                        hint: l10n.evidenceInputPlaceholder,
                        enabled: !_sending,
                        fill: fieldFill,
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 14),
                      _FieldLabel(l10n.evidenceAmountApplied),
                      _EvidenceField(
                        controller: _amount,
                        hint: l10n.evidenceAmountHint,
                        enabled: !_sending,
                        fill: fieldFill,
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _FieldLabel(l10n.evidenceNotes),
                _EvidenceField(
                  controller: _notes,
                  hint: l10n.evidenceNotesHint,
                  enabled: !_sending,
                  fill: fieldFill,
                  tall: true,
                ),
                if (_locating) ...[
                  const SizedBox(height: 16),
                  _LocationCard(
                    title: l10n.evidenceRecheckLoading,
                    body: l10n.evidenceLocationLoadingBody,
                    background: MuyuColors.locateBg,
                    color: MuyuColors.forest,
                  ),
                ],
                if (_location != null && !_locating) ...[
                  const SizedBox(height: 16),
                  _LocationCard(
                    title: l10n.evidenceLocationOk,
                    body: l10n.evidenceLocationOkBody(_location!.accuracyMeters),
                    background: MuyuColors.locateBg,
                    color: MuyuColors.forest,
                  ),
                ],
                if (_location == null && !_locating && _locationFailure != null) ...[
                  const SizedBox(height: 16),
                  _LocationCard(
                    title: l10n.evidenceLocationWrong,
                    body: l10n.evidenceLocationWrongBody,
                    background: MuyuColors.pendingBackground,
                    color: MuyuColors.pendingText,
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: _sending ? null : _locate,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      foregroundColor: MuyuColors.forest,
                      side: const BorderSide(color: MuyuColors.forest),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    ),
                    child: Text(l10n.evidenceRecheck),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: const TextStyle(color: MuyuColors.errorBorder)),
                ],
                const SizedBox(height: 24),
                MuyuActionButton(
                  label: l10n.evidenceContinue,
                  color: MuyuColors.action,
                  enabled: _ready,
                  onTap: _ready ? _send : null,
                ),
              ],
            ),
          ),
            ],
          ),
          if (!keyboardOpen)
            Align(
              alignment: Alignment.bottomCenter,
              child: FarmerBottomBar(
                selectedTab: FarmerTab.home,
                onTabSelected: (_) => Navigator.of(context).popUntil((route) => route.isFirst),
              ),
            ),
        ],
      ),
    );
  }
}

class _PhotoAction extends StatelessWidget {
  const _PhotoAction({required this.label, required this.filled, required this.onTap});

  final String label;
  final bool filled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: filled ? MuyuColors.forest : Colors.white,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          height: 48,
          width: double.infinity,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: filled ? null : const Border.fromBorderSide(BorderSide(color: MuyuColors.forest)),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: MuyuFonts.urbanist,
              fontWeight: FontWeight.w700,
              fontSize: 15,
              color: filled ? Colors.white : MuyuColors.forest,
            ),
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: const TextStyle(
        fontFamily: MuyuFonts.urbanist,
        fontWeight: FontWeight.w700,
        fontSize: 15,
      ),
    ),
  );
}

class _EvidenceField extends StatelessWidget {
  const _EvidenceField({
    required this.controller,
    required this.hint,
    required this.fill,
    this.enabled = true,
    this.tall = false,
    this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final Color fill;
  final bool enabled;
  final bool tall;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      enabled: enabled,
      maxLines: tall ? 4 : 1,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0x66000000), fontSize: 15),
        filled: true,
        fillColor: fill,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(tall ? 20 : 12),
          borderSide: BorderSide(color: MuyuColors.forest.withValues(alpha: 0.4)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(tall ? 20 : 12),
          borderSide: BorderSide(color: MuyuColors.forest.withValues(alpha: 0.4)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(tall ? 20 : 12),
          borderSide: const BorderSide(color: MuyuColors.forest),
        ),
      ),
    );
  }
}

class _LocationCard extends StatelessWidget {
  const _LocationCard({
    required this.title,
    required this.body,
    required this.background,
    required this.color,
  });

  final String title;
  final String body;
  final Color background;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(20)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontFamily: MuyuFonts.urbanist,
            fontWeight: FontWeight.w600,
            fontSize: 16,
            color: color,
          ),
        ),
        const SizedBox(height: 4),
        Text(body, style: TextStyle(fontSize: 14, color: color.withValues(alpha: 0.85))),
      ],
    ),
  );
}
