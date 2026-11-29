import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../../../core/designsystem/components/farmer_bottom_bar.dart';
import '../../../../core/designsystem/components/green_title_header.dart';
import '../../../../core/designsystem/components/plot_photo.dart';
import '../../../../core/designsystem/components/publish_stepper.dart';
import '../../../../core/designsystem/components/rounded_frame.dart';
import '../../../../core/location/plot_location_map.dart';
import '../../../../core/theme/muyu_colors.dart';
import '../../../../core/theme/muyu_theme.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../labor_execution/application/milestone_evidence_service.dart';
import '../../application/farmer_plots_controller.dart';
import '../../domain/farmer_plot.dart';
import '../../domain/farmer_plot_repository.dart';
import '../../domain/plot_finance.dart';
import 'publish_success_screen.dart';

const _cycleOptions = [3, 6, 9, 12];
const _provinces = ['Chachapoyas', 'Bagua', 'Utcubamba', 'Cuzco', 'Cusco', 'Quispicanchi'];

/// Result popped when the farmer leaves the success screen for home.
const publishGoHomeResult = 'home';

/// Three-step publish/edit flow matching Kotlin `PublishPlotInfoScreen`,
/// `PublishPlotLocationScreen` and `PublishPlotFinancingScreen`.
/// New plots pop a [FarmerPlot] or [publishGoHomeResult]. Edits pop the updated plot.
class PublishPlotScreen extends ConsumerStatefulWidget {
  const PublishPlotScreen({super.key, this.existing});

  final FarmerPlot? existing;

  @override
  ConsumerState<PublishPlotScreen> createState() => _PublishPlotScreenState();
}

class _PublishPlotScreenState extends ConsumerState<PublishPlotScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _crop = TextEditingController();
  final _area = TextEditingController();
  final _region = TextEditingController();
  final _province = TextEditingController();
  final _district = TextEditingController();
  final _address = TextEditingController();
  final _amount = TextEditingController();
  DateTime? _harvest;
  bool _harvestMissing = false;
  int _cycleMonths = 6;
  bool _acceptedCustody = false;
  bool _publishing = false;
  int _step = 0;
  PlotFailure? _failure;
  String? _coverUri;
  List<String> _extraUris = const [];
  double? _latitude;
  double? _longitude;
  int? _accuracyMeters;
  bool _locating = false;
  FarmerPlot? _published;

  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final plot = widget.existing;
    if (plot == null) return;
    _name.text = plot.name;
    _crop.text = plot.crop;
    _area.text = plot.area;
    _fillPlace(plot.place);
    final amount = PlotFinance.parseAmount(plot.amount);
    _amount.text = amount == amount.roundToDouble()
        ? amount.round().toString()
        : amount.toString();
    _harvest = _parseHarvest(plot.harvestDate);
    _cycleMonths = _parseCycle(plot.cycle);
    _coverUri = plot.imageUri;
    _latitude = plot.latitude;
    _longitude = plot.longitude;
    final accuracy = plot.rawJson['accuracyMeters'];
    _accuracyMeters = accuracy is int ? accuracy : int.tryParse('$accuracy');
    _acceptedCustody = true;
  }

  void _fillPlace(String place) {
    final parts = place.split(',').map((part) => part.trim()).where((part) => part.isNotEmpty).toList();
    if (parts.length >= 4) {
      _address.text = parts[0];
      _district.text = parts[1];
      _province.text = _matchListed(parts[2]);
      _region.text = parts[3];
    } else if (parts.length == 3) {
      _district.text = parts[0];
      _province.text = _matchListed(parts[1]);
      _region.text = parts[2];
    } else if (parts.length == 2) {
      _province.text = _matchListed(parts[0]);
      _region.text = parts[1];
    } else if (parts.isNotEmpty) {
      _region.text = parts.first;
    }
  }

  DateTime? _parseHarvest(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return null;
    for (final pattern in ['d MMM yyyy', 'd MMMM yyyy', 'yyyy-MM-dd']) {
      try {
        return DateFormat(pattern, 'en_US').parseStrict(value);
      } on FormatException {
        continue;
      }
    }
    return DateTime.tryParse(value);
  }

  int _parseCycle(String raw) {
    final match = RegExp(r'(\d+)').firstMatch(raw);
    final months = int.tryParse(match?.group(1) ?? '') ?? 6;
    return _cycleOptions.contains(months) ? months : 6;
  }

  @override
  void dispose() {
    for (final c in [_name, _crop, _area, _region, _province, _district, _address, _amount]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickHarvest() async {
    final today = DateTime.now();
    final minDate = today.add(const Duration(days: 1));
    final current = _harvest;
    final firstDate = current != null && current.isBefore(minDate) ? current : minDate;
    final initial = current ?? today.add(const Duration(days: 90));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(firstDate) ? firstDate : initial,
      firstDate: firstDate,
      lastDate: DateTime(today.year + 5, today.month, today.day),
      initialEntryMode: DatePickerEntryMode.calendarOnly,
    );
    if (picked != null) {
      setState(() {
        _harvest = picked;
        _harvestMissing = false;
      });
    }
  }

  Future<void> _pickPhoto() async {
    final uri = await ref.read(evidencePhotoPickerProvider)(ImageSource.gallery);
    if (uri == null || !mounted) return;
    setState(() {
      if (_coverUri == null) {
        _coverUri = uri;
      } else {
        _extraUris = [..._extraUris, uri];
      }
    });
  }

  Future<void> _locate() async {
    FocusScope.of(context).unfocus();
    setState(() => _locating = true);
    try {
      final location = await requestPlotLocation();
      if (!mounted) return;
      setState(() {
        _latitude = location.latitude;
        _longitude = location.longitude;
        _accuracyMeters = location.accuracyMeters;
        _locating = false;
      });
      final place = await reverseGeocode(location.latitude, location.longitude);
      if (!mounted || place == null) return;
      setState(() {
        if (place.region.isNotEmpty) _region.text = place.region;
        if (place.province.isNotEmpty) _province.text = _matchListed(place.province);
        if (place.district.isNotEmpty) _district.text = _matchListed(place.district);
        if (place.address.isNotEmpty) _address.text = place.address;
      });
      _formKey.currentState?.validate();
    } on Object {
      if (mounted) setState(() => _locating = false);
    }
  }

  String _matchListed(String value) {
    final needle = value.toLowerCase();
    for (final option in _provinces) {
      if (needle == option.toLowerCase() || needle.contains(option.toLowerCase())) return option;
    }
    return value;
  }

  void _next() {
    final valid = _formKey.currentState!.validate();
    final harvestOk = _step != 0 || _harvest != null;
    setState(() => _harvestMissing = !harvestOk);
    if (valid && harvestOk) setState(() => _step++);
  }

  void _back() {
    if (_published != null) {
      Navigator.of(context).pop(publishGoHomeResult);
      return;
    }
    if (_step == 0 || _publishing) {
      if (!_publishing) Navigator.of(context).pop();
      return;
    }
    setState(() {
      _step--;
      _failure = null;
    });
  }

  String _areaValue() {
    final raw = _area.text.trim();
    if (raw.isEmpty) return raw;
    return raw.toLowerCase().contains('ha') ? raw : '$raw ha';
  }

  String _placeValue() => [
    _address,
    _district,
    _province,
    _region,
  ].map((c) => c.text.trim()).where((part) => part.isNotEmpty).join(', ');

  Future<void> _submit() async {
    if (_editing) {
      await _saveEdits();
    } else {
      await _publish();
    }
  }

  Future<void> _saveEdits() async {
    if (!_formKey.currentState!.validate()) return;
    final harvest = _harvest;
    final existing = widget.existing;
    if (harvest == null || existing == null) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _publishing = true;
      _failure = null;
    });
    final updated = FarmerPlot(
      id: existing.id,
      name: _name.text.trim(),
      crop: _crop.text.trim(),
      area: _areaValue(),
      harvestDate: DateFormat('d MMM yyyy', 'en_US').format(harvest),
      place: _placeValue(),
      stage: existing.stage,
      progress: existing.progress,
      status: existing.status,
      amount: PlotFinance.formatAmount(PlotFinance.parseAmount(_amount.text)),
      cycle: '$_cycleMonths months',
      milestones: existing.milestones,
      ownerEmail: existing.ownerEmail,
      ownerName: existing.ownerName,
      publishedAt: existing.publishedAt,
      imageUri: _coverUri,
      fundedByEmail: existing.fundedByEmail,
      latitude: _latitude,
      longitude: _longitude,
      milestoneStates: existing.milestoneStates,
      weatherMeasures: existing.weatherMeasures,
      rawJson: {
        ...existing.rawJson,
        if (_accuracyMeters != null) 'accuracyMeters': _accuracyMeters,
      },
    );
    try {
      await ref.read(farmerPlotsProvider.notifier).updatePlot(updated);
      if (mounted) Navigator.of(context).pop(updated);
    } on PlotException catch (e) {
      if (mounted) setState(() => _failure = e.failure);
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  Future<void> _publish() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _publishing = true;
      _failure = null;
    });
    try {
      final plot = await ref.read(farmerPlotsProvider.notifier).publish(
        NewFarmerPlot(
          name: _name.text.trim(),
          crop: _crop.text.trim(),
          area: _areaValue(),
          harvestDate: DateFormat('d MMM yyyy', 'en_US').format(_harvest!),
          place: _placeValue(),
          amount: PlotFinance.formatAmount(PlotFinance.parseAmount(_amount.text)),
          cycle: '$_cycleMonths months',
          imageUri: _coverUri,
          latitude: _latitude,
          longitude: _longitude,
          accuracyMeters: _accuracyMeters,
        ),
      );
      if (mounted) setState(() => _published = plot);
    } on PlotException catch (e) {
      if (mounted) setState(() => _failure = e.failure);
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  String? _required(String? value) =>
      (value ?? '').trim().isEmpty ? AppLocalizations.of(context).publishRequired : null;

  String? _positiveNumber(String? value) => PlotFinance.parseAmount(value ?? '') > 0
      ? null
      : AppLocalizations.of(context).publishNumberInvalid;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final published = _published;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return PopScope(
      canPop: _step == 0 && !_publishing && published == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: MuyuColors.background,
        resizeToAvoidBottomInset: true,
        body: Stack(
          children: [
            Column(
              children: [
                if (published == null)
                  GreenTitleHeader(
                    title: _editing ? l10n.publishEditPlot : l10n.publishTitle,
                    onBack: _back,
                  ),
                Expanded(
                  child: published != null
                      ? PublishSuccessScreen(
                          plot: published,
                          onViewPlot: () => Navigator.of(context).pop(published),
                          onHome: () => Navigator.of(context).pop(publishGoHomeResult),
                        )
                      : Form(
                          key: _formKey,
                          child: ListView(
                            padding: EdgeInsets.fromLTRB(
                              18,
                              12,
                              18,
                              (keyboardOpen ? 24 : farmerScrollBottomInset) + 12,
                            ),
                            children: [
                              PublishStepper(
                                currentStep: _step + 1,
                                section: [
                                  l10n.publishStepInfo,
                                  l10n.publishStepLocation,
                                  l10n.publishStepFinancing,
                                ][_step],
                              ),
                              const SizedBox(height: 12),
                              ...switch (_step) {
                                0 => _infoStep(l10n),
                                1 => _locationStep(l10n),
                                _ => _financingStep(l10n),
                              },
                            ],
                          ),
                        ),
                ),
              ],
            ),
            if (!keyboardOpen)
              Align(
                alignment: Alignment.bottomCenter,
                child: FarmerBottomBar(
                  selectedTab: FarmerTab.plot,
                  onTabSelected: (_) {
                    if (!_publishing) Navigator.of(context).pop();
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _infoStep(AppLocalizations l10n) => [
    _CoverPhoto(
      imageUri: _coverUri,
      onPick: _pickPhoto,
      onClear: () => setState(() {
        _coverUri = _extraUris.isEmpty ? null : _extraUris.first;
        if (_extraUris.isNotEmpty) _extraUris = _extraUris.skip(1).toList();
      }),
    ),
    const SizedBox(height: 10),
    Row(
      children: [
        for (final uri in _extraUris.take(2)) ...[
          _ThumbPhoto(
            imageUri: uri,
            onClear: () => setState(() => _extraUris = _extraUris.where((item) => item != uri).toList()),
          ),
          const SizedBox(width: 7),
        ],
        _AddPhotoTile(onTap: _pickPhoto),
      ],
    ),
    const SizedBox(height: 12),
    _FieldLabel(l10n.publishPlotName),
    _PublishField(hint: l10n.publishPlotNameHint, controller: _name, validator: _required),
    const SizedBox(height: 10),
    _FieldLabel(l10n.publishCrop),
    _PublishField(hint: l10n.publishCropHint, controller: _crop, validator: _required),
    const SizedBox(height: 10),
    Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _FieldLabel(l10n.publishArea),
              _PublishField(hint: l10n.publishAreaHint, controller: _area, validator: _required),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _FieldLabel(l10n.publishHarvest),
              _HarvestField(
                hint: l10n.publishHarvestHint,
                value: _harvest,
                error: _harvestMissing ? l10n.publishRequired : null,
                onTap: _pickHarvest,
              ),
            ],
          ),
        ),
      ],
    ),
    const SizedBox(height: 16),
    _ForestButton(label: l10n.publishNextLocation, onTap: _next),
  ];

  List<Widget> _locationStep(AppLocalizations l10n) => [
    Material(
      color: MuyuColors.locateBg,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: _locating ? null : _locate,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: MuyuColors.olive),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.my_location, color: MuyuColors.navBar, size: 22),
              const SizedBox(width: 10),
              Text(
                _locating ? l10n.publishLocating : l10n.publishUseLocation,
                style: const TextStyle(
                  fontFamily: MuyuFonts.urbanist,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: MuyuColors.navBar,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    const SizedBox(height: 16),
    PlotLocationMap(latitude: _latitude, longitude: _longitude),
    const SizedBox(height: 16),
    _FieldLabel(l10n.publishRegion, semibold: true),
    _PublishField(controller: _region, validator: _required, radius: 16),
    const SizedBox(height: 10),
    Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _FieldLabel(l10n.publishProvince, semibold: true),
              _SuggestField(
                controller: _province,
                validator: _required,
                options: _provinces,
              ),
            ],
          ),
        ),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _FieldLabel(l10n.publishDistrict, semibold: true),
              _SuggestField(
                controller: _district,
                validator: _required,
                options: _provinces,
              ),
            ],
          ),
        ),
      ],
    ),
    const SizedBox(height: 10),
    _FieldLabel(l10n.publishAddress, semibold: true),
    _PublishField(hint: l10n.publishAddressHint, controller: _address, validator: _required, radius: 16),
    const SizedBox(height: 16),
    _ForestButton(label: l10n.publishNextFinancing, height: 56, onTap: _next),
  ];

  List<Widget> _financingStep(AppLocalizations l10n) {
    final amounts = PlotFinance.disbursement(PlotFinance.parseAmount(_amount.text));
    final names = [
      l10n.publishPlanPlanting,
      l10n.publishPlanIrrigation,
      l10n.publishPlanFertilization,
      l10n.publishPlanHarvest,
    ];
    return [
      _FieldLabel(l10n.publishTotal, semibold: true),
      _PublishField(
        controller: _amount,
        validator: _positiveNumber,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onChanged: (_) => setState(() {}),
        radius: 16,
        bold: true,
      ),
      const SizedBox(height: 14),
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _FieldLabel(l10n.publishCycle, semibold: true),
                _ChoiceField(
                  value: l10n.publishCycleMonths(_cycleMonths),
                  options: [for (final months in _cycleOptions) l10n.publishCycleMonths(months)],
                  onSelected: (label) {
                    final months = _cycleOptions.firstWhere(
                      (option) => l10n.publishCycleMonths(option) == label,
                      orElse: () => _cycleMonths,
                    );
                    setState(() => _cycleMonths = months);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _FieldLabel(l10n.publishMilestones, semibold: true),
                const _PublishField(readOnlyValue: FarmerPlot.fixedMilestones, radius: 16),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 18),
      Text(
        l10n.publishPlan,
        style: const TextStyle(
          fontFamily: MuyuFonts.urbanist,
          fontWeight: FontWeight.w700,
          fontSize: 18,
        ),
      ),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: MuyuColors.milestoneBorder),
        ),
        child: Column(
          children: [
            for (var i = 0; i < names.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: MuyuColors.milestoneBorder),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 14,
                      backgroundColor: MuyuColors.milestoneCircle,
                      child: Text(
                        '${i + 1}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: MuyuColors.milestoneCircleText,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        names[i],
                        style: const TextStyle(
                          fontFamily: MuyuFonts.urbanist,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    Text(
                      PlotFinance.formatAmount(amounts[i]),
                      style: const TextStyle(
                        fontFamily: MuyuFonts.urbanist,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: MuyuColors.publishFundsBg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            const Icon(Icons.verified_user_outlined, color: MuyuColors.publishFundsText),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                l10n.publishFundsHeld,
                style: const TextStyle(
                  fontFamily: MuyuFonts.urbanist,
                  fontSize: 13,
                  height: 1.35,
                  color: MuyuColors.publishFundsText,
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: () => setState(() => _acceptedCustody = !_acceptedCustody),
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: MuyuColors.olive.withValues(alpha: 0.6)),
            ),
            child: Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _acceptedCustody ? MuyuColors.planBadgeText : Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _acceptedCustody ? MuyuColors.planBadgeText : MuyuColors.checkbox,
                    ),
                  ),
                  child: _acceptedCustody
                      ? const Text('✓', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.publishAcceptCustody,
                    style: const TextStyle(fontFamily: MuyuFonts.urbanist, fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      if (_failure != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Semantics(
            liveRegion: true,
            child: Text(
              _failure == PlotFailure.network ? l10n.loginNetworkError : l10n.publishRejected,
              style: const TextStyle(color: MuyuColors.errorBorder, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      const SizedBox(height: 20),
      _OliveButton(
        label: _editing ? l10n.publishSaveChanges : l10n.publishConfirmShort,
        enabled: _acceptedCustody && !_publishing,
        loading: _publishing,
        onTap: _submit,
      ),
    ];
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text, {this.semibold = false});
  final String text;
  final bool semibold;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: semibold ? 0 : 4, bottom: semibold ? 6 : 8),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: MuyuFonts.urbanist,
          fontWeight: semibold ? FontWeight.w600 : FontWeight.w400,
          fontSize: semibold ? 15 : 16,
        ),
      ),
    );
  }
}

class _PublishField extends StatelessWidget {
  const _PublishField({
    this.hint = '',
    this.controller,
    this.validator,
    this.keyboardType,
    this.inputFormatters,
    this.onChanged,
    this.radius = 20,
    this.bold = false,
    this.readOnlyValue,
    this.suffix,
  });

  final String hint;
  final TextEditingController? controller;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final double radius;
  final bool bold;
  final String? readOnlyValue;
  final Widget? suffix;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontFamily: MuyuFonts.urbanist,
      fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      fontSize: bold ? 16 : 15,
      color: Colors.black,
    );
    return TextFormField(
      controller: controller,
      readOnly: readOnlyValue != null,
      initialValue: controller == null ? readOnlyValue : null,
      enabled: readOnlyValue == null,
      validator: validator,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      onChanged: onChanged,
      textInputAction: TextInputAction.next,
      style: style,
      decoration: InputDecoration(
        suffixIcon: suffix,
        hintText: hint,
        hintStyle: style.copyWith(color: Colors.black.withValues(alpha: 0.5)),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: const BorderSide(color: MuyuColors.olive),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide(color: MuyuColors.olive.withValues(alpha: 0.6)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: const BorderSide(color: MuyuColors.olive, width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: const BorderSide(color: MuyuColors.errorBorder),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: const BorderSide(color: MuyuColors.errorBorder),
        ),
      ),
    );
  }
}

class _HarvestField extends StatelessWidget {
  const _HarvestField({
    required this.hint,
    required this.value,
    required this.error,
    required this.onTap,
  });

  final String hint;
  final DateTime? value;
  final String? error;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final date = value;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: InputDecorator(
        decoration: InputDecoration(
          errorText: error,
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(20),
            borderSide: const BorderSide(color: MuyuColors.olive),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(20),
            borderSide: const BorderSide(color: MuyuColors.olive),
          ),
        ),
        child: Text(
          date == null ? hint : MaterialLocalizations.of(context).formatMediumDate(date),
          style: TextStyle(
            fontFamily: MuyuFonts.urbanist,
            fontSize: 15,
            color: date == null ? Colors.black.withValues(alpha: 0.5) : Colors.black,
          ),
        ),
      ),
    );
  }
}

class _SuggestField extends StatelessWidget {
  const _SuggestField({required this.controller, required this.validator, required this.options});

  final TextEditingController controller;
  final String? Function(String?) validator;
  final List<String> options;

  @override
  Widget build(BuildContext context) {
    return _PublishField(
      controller: controller,
      validator: validator,
      radius: 16,
      suffix: PopupMenuButton<String>(
        onSelected: (value) => controller.text = value,
        itemBuilder: (context) => [
          for (final option in options) PopupMenuItem(value: option, child: Text(option)),
        ],
        icon: const Icon(Icons.expand_more, color: MuyuColors.forest),
      ),
    );
  }
}

class _ChoiceField extends StatelessWidget {
  const _ChoiceField({required this.value, required this.options, required this.onSelected});

  final String value;
  final List<String> options;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      onSelected: onSelected,
      color: Colors.white,
      itemBuilder: (context) => [
        for (final option in options) PopupMenuItem(value: option, child: Text(option)),
      ],
      child: InputDecorator(
        decoration: InputDecoration(
          filled: true,
          fillColor: Colors.white,
          suffixIcon: const Icon(Icons.expand_more, color: MuyuColors.forest),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: MuyuColors.olive.withValues(alpha: 0.6)),
          ),
        ),
        child: Text(
          value,
          style: const TextStyle(fontFamily: MuyuFonts.urbanist, fontSize: 15),
        ),
      ),
    );
  }
}

class _ForestButton extends StatelessWidget {
  const _ForestButton({required this.label, required this.onTap, this.height = 62});

  final String label;
  final VoidCallback onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: MuyuColors.forest,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: Center(
            child: Text(
              label,
              style: const TextStyle(
                fontFamily: MuyuFonts.urbanist,
                fontWeight: FontWeight.w700,
                fontSize: 18,
                color: Color(0xFFFFFEFE),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OliveButton extends StatelessWidget {
  const _OliveButton({
    required this.label,
    required this.enabled,
    required this.loading,
    required this.onTap,
  });

  final String label;
  final bool enabled;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: enabled ? MuyuColors.olive : const Color(0xFFD9D9D9),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          height: 56,
          width: double.infinity,
          child: Center(
            child: loading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : Text(
                    label,
                    style: TextStyle(
                      fontFamily: MuyuFonts.urbanist,
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                      color: enabled ? Colors.white : Colors.black.withValues(alpha: 0.55),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _CoverPhoto extends StatelessWidget {
  const _CoverPhoto({required this.imageUri, required this.onPick, required this.onClear});

  final String? imageUri;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return RoundedFrame(
      height: 158,
      radius: 20,
      borderWidth: 1.5,
      borderColor: MuyuColors.olive,
      fill: MuyuColors.addPhoto,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onTap: onPick,
            child: imageUri == null
                ? const ColoredBox(
                    color: MuyuColors.addPhoto,
                    child: Icon(Icons.add_photo_alternate, size: 48, color: MuyuColors.action),
                  )
                : PlotPhoto(source: imageUri, description: l10n.publishCoverImage, height: 158),
          ),
          Positioned(
            left: 10,
            top: 11,
            child: Container(
              height: 30,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: MuyuColors.coverChip,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.photo, size: 16, color: MuyuColors.coverText),
                  const SizedBox(width: 6),
                  Text(
                    l10n.publishCover,
                    style: const TextStyle(
                      fontFamily: MuyuFonts.urbanist,
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
                      color: MuyuColors.coverText,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 8,
            top: 8,
            child: GestureDetector(
              onTap: onClear,
              child: const CircleAvatar(
                radius: 12,
                backgroundColor: Colors.black54,
                child: Icon(Icons.close, size: 14, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ThumbPhoto extends StatelessWidget {
  const _ThumbPhoto({required this.imageUri, required this.onClear});

  final String imageUri;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return RoundedFrame(
      width: 118,
      height: 94,
      radius: 10,
      borderWidth: 1.5,
      borderColor: MuyuColors.olive,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PlotPhoto(
            source: imageUri,
            description: AppLocalizations.of(context).publishCoverImage,
            height: 94,
          ),
          Positioned(
            right: 4,
            top: 4,
            child: GestureDetector(
              onTap: onClear,
              child: const CircleAvatar(
                radius: 8,
                backgroundColor: Colors.black54,
                child: Icon(Icons.close, size: 10, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddPhotoTile extends StatelessWidget {
  const _AddPhotoTile({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: DashedRoundedBorder(
        radius: 10,
        color: MuyuColors.olive,
        child: SizedBox(
          width: 118,
          height: 94,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: MuyuColors.addPhoto,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.add_circle_outline, color: MuyuColors.addPhotoText),
                const SizedBox(height: 6),
                Text(
                  l10n.publishAddPhoto,
                  style: const TextStyle(
                    fontFamily: MuyuFonts.urbanist,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: MuyuColors.addPhotoText,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
