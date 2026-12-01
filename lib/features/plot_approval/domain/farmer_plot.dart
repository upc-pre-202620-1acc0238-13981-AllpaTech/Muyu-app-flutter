import 'harvest_delivery.dart';
import 'plot.dart';
import 'plot_activity.dart';

/// A plot as the backend stores it, with the fields of Kotlin's `PlotRecord`,
/// so plots published from either app read the same.
class FarmerPlot {
  const FarmerPlot({
    required this.id,
    required this.name,
    required this.crop,
    required this.area,
    required this.harvestDate,
    required this.place,
    required this.stage,
    required this.progress,
    required this.status,
    required this.amount,
    required this.cycle,
    required this.milestones,
    required this.ownerEmail,
    required this.ownerName,
    required this.publishedAt,
    this.imageUri,
    this.fundedByEmail,
    this.latitude,
    this.longitude,
    this.milestoneStates = const [],
    this.weatherMeasures = const [],
    this.rawJson = const {},
  });

  static const String statusAvailable = 'available';
  static const String stagePublished = 'Published';

  /// Every published plot is paid in these four milestones.
  static const String fixedMilestones = '4';

  final int id;
  final String name;
  final String crop;
  final String area;
  final String harvestDate;
  final String place;
  final String stage;
  final int progress;
  final String status;
  final String amount;
  final String cycle;
  final String milestones;
  final String ownerEmail;
  final String ownerName;
  final String publishedAt;
  final String? imageUri;
  final String? fundedByEmail;
  final double? latitude;
  final double? longitude;
  final List<MilestoneState> milestoneStates;
  final List<WeatherMeasure> weatherMeasures;

  /// Backend fields not yet modeled by Flutter (visits, harvest incidents,
  /// etc.). Keeping them prevents a weather-measure update from erasing data
  /// written by another client.
  final Map<String, dynamic> rawJson;

  bool get isFunded =>
      status == 'funded' || status == 'approved' || (fundedByEmail?.trim().isNotEmpty ?? false);

  bool isOwnedBy(String email) => ownerEmail.toLowerCase() == email.toLowerCase();

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return [name, crop, place].any((value) => value.toLowerCase().contains(q));
  }

  FarmerPlot copyWith({
    String? name,
    String? crop,
    String? area,
    String? harvestDate,
    String? place,
    String? amount,
    String? cycle,
    String? imageUri,
    double? latitude,
    double? longitude,
    List<WeatherMeasure>? weatherMeasures,
    Map<String, dynamic>? rawJson,
  }) => FarmerPlot(
    id: id,
    name: name ?? this.name,
    crop: crop ?? this.crop,
    area: area ?? this.area,
    harvestDate: harvestDate ?? this.harvestDate,
    place: place ?? this.place,
    stage: stage,
    progress: progress,
    status: status,
    amount: amount ?? this.amount,
    cycle: cycle ?? this.cycle,
    milestones: milestones,
    ownerEmail: ownerEmail,
    ownerName: ownerName,
    publishedAt: publishedAt,
    fundedByEmail: fundedByEmail,
    imageUri: imageUri ?? this.imageUri,
    latitude: latitude ?? this.latitude,
    longitude: longitude ?? this.longitude,
    milestoneStates: milestoneStates,
    weatherMeasures: weatherMeasures ?? this.weatherMeasures,
    rawJson: rawJson ?? this.rawJson,
  );

  /// The plot after a merchant funds it, as Kotlin `BackendStateStore.fundPlot`
  /// writes it: funded, at the planting stage, with its milestone plan.
  FarmerPlot fundedBy(String merchantEmail) => _with(
    stage: 'Planting',
    progress: 10,
    status: 'funded',
    fundedByEmail: merchantEmail,
    milestoneStates: milestoneStates.isEmpty ? MilestoneState.seed() : milestoneStates,
  );

  /// The milestone the farmer records next: one sent back for correction first,
  /// then the first pending one, as Kotlin `Plot.currentMilestone`.
  MilestoneState? get currentMilestone {
    for (final milestone in milestoneStates) {
      if (milestone.needsCorrection) return milestone;
    }
    for (final milestone in milestoneStates) {
      if (milestone.status == MilestoneState.statusPending) return milestone;
    }
    return null;
  }

  MilestoneState? milestone(String key) {
    for (final item in milestoneStates) {
      if (item.key == key) return item;
    }
    return null;
  }

  /// The plot with [updated] saved, moving stage and progress the way Kotlin
  /// `BackendStateStore.updateMilestone` does.
  FarmerPlot withMilestone(MilestoneState updated) {
    final exists = milestoneStates.any((item) => item.key == updated.key);
    final states = exists
        ? [for (final item in milestoneStates) item.key == updated.key ? updated : item]
        : [...milestoneStates, updated];
    final index = MilestoneState.planKeys.indexOf(updated.key);
    final moves = updated.isApproved || updated.isSubmitted;
    return _with(
      stage: MilestoneState.stageTitle(updated.key),
      progress: moves ? ((index + 1) * 25).clamp(0, 100) : progress,
      milestoneStates: states,
    );
  }

  /// When the merchant confirmed receiving the harvest, empty until then.
  String get harvestReceivedAt => rawJson['harvestReceivedAt'] as String? ?? '';
  String get harvestReceivedBy => rawJson['harvestReceivedBy'] as String? ?? '';

  /// Delivery problems the merchant reported (Kotlin `HarvestIncident`).
  List<HarvestIncident> get harvestIncidents =>
      (rawJson['harvestIncidents'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(HarvestIncident.fromJson)
          .toList();

  /// Kotlin `Plot.harvestDeliveryState`: the delivery opens once the harvest
  /// milestone is approved and closes when the merchant confirms receipt.
  HarvestDeliveryState get harvestDeliveryState {
    if (harvestReceivedAt.isNotEmpty) return HarvestDeliveryState.received;
    final harvestApproved = milestone('harvest')?.isApproved ?? false;
    if (status != 'funded' || !harvestApproved) return HarvestDeliveryState.notReady;
    return harvestIncidents.isEmpty
        ? HarvestDeliveryState.pending
        : HarvestDeliveryState.withIncident;
  }

  /// The plot after the merchant confirms the harvest, as Kotlin `confirmHarvestReceived`.
  FarmerPlot harvestReceived({required String by, required String at}) => _with(
    stage: 'Harvest received',
    rawJson: {...rawJson, 'harvestReceivedAt': at, 'harvestReceivedBy': by},
  );

  /// The plot with one more delivery incident, as Kotlin `reportHarvestIncident`.
  FarmerPlot withHarvestIncident(HarvestIncident incident) => _with(
    rawJson: {
      ...rawJson,
      'harvestIncidents': [for (final item in harvestIncidents) item.toJson(), incident.toJson()],
    },
  );

  FarmerPlot _with({
    String? stage,
    int? progress,
    String? status,
    String? fundedByEmail,
    List<MilestoneState>? milestoneStates,
    Map<String, dynamic>? rawJson,
  }) => FarmerPlot(
    id: id,
    name: name,
    crop: crop,
    area: area,
    harvestDate: harvestDate,
    place: place,
    stage: stage ?? this.stage,
    progress: progress ?? this.progress,
    status: status ?? this.status,
    amount: amount,
    cycle: cycle,
    milestones: milestones,
    ownerEmail: ownerEmail,
    ownerName: ownerName,
    publishedAt: publishedAt,
    fundedByEmail: fundedByEmail ?? this.fundedByEmail,
    imageUri: imageUri,
    latitude: latitude,
    longitude: longitude,
    milestoneStates: milestoneStates ?? this.milestoneStates,
    weatherMeasures: weatherMeasures,
    rawJson: rawJson ?? this.rawJson,
  );

  factory FarmerPlot.fromJson(Map<String, dynamic> json) => FarmerPlot(
    id: (json['id'] as num?)?.toInt() ?? 0,
    name: json['name'] as String? ?? '',
    crop: json['crop'] as String? ?? '',
    area: json['area'] as String? ?? '',
    harvestDate: json['harvestDate'] as String? ?? '',
    place: json['place'] as String? ?? '',
    stage: json['stage'] as String? ?? '',
    progress: (json['progress'] as num?)?.toInt() ?? 0,
    status: (json['status'] as String? ?? '').trim().toLowerCase(),
    amount: json['amount'] as String? ?? '',
    cycle: json['cycle'] as String? ?? '',
    milestones: json['milestones'] as String? ?? '',
    ownerEmail: json['ownerEmail'] as String? ?? '',
    ownerName: json['ownerName'] as String? ?? '',
    publishedAt: json['publishedAt'] as String? ?? '',
    imageUri: _plotImageFromJson(json),
    fundedByEmail: json['fundedByEmail'] as String?,
    latitude: (json['latitude'] as num?)?.toDouble(),
    longitude: (json['longitude'] as num?)?.toDouble(),
    milestoneStates: (json['milestoneStates'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(MilestoneState.fromJson)
        .toList(),
    weatherMeasures: (json['weatherMeasures'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(WeatherMeasure.fromJson)
        .toList(),
    rawJson: Map<String, dynamic>.from(json),
  );

  /// The full record, including the empty fields Kotlin expects on a new plot.
  Map<String, dynamic> toJson() => {
    ...rawJson,
    'id': id,
    'name': name,
    'crop': crop,
    'area': area,
    'harvestDate': harvestDate,
    'place': place,
    'stage': stage,
    'progress': progress,
    'status': status,
    'amount': amount,
    'cycle': cycle,
    'milestones': milestones,
    'imageUri': imageUri,
    'ownerEmail': ownerEmail,
    'ownerName': ownerName,
    'fundedByEmail': fundedByEmail,
    'latitude': latitude,
    'longitude': longitude,
    'accuracyMeters': rawJson['accuracyMeters'],
    'publishedAt': publishedAt,
    'milestoneStates': milestoneStates.map((item) => item.toJson()).toList(),
    'visitOutcome': rawJson['visitOutcome'] ?? '',
    'visitDate': rawJson['visitDate'] ?? '',
    'agreedPrice': rawJson['agreedPrice'] ?? '',
    'harvestReceivedAt': rawJson['harvestReceivedAt'] ?? '',
    'harvestReceivedBy': rawJson['harvestReceivedBy'] ?? '',
    'harvestIncidents': rawJson['harvestIncidents'] ?? const <Object>[],
    'weatherMeasures': weatherMeasures.map((item) => item.toJson()).toList(),
  };

  /// Catalog/funding screens that still take the slim [Plot] model.
  Plot toPlot() => Plot(
    id: id,
    name: name,
    crop: crop,
    area: area,
    place: place,
    amount: amount,
    status: status,
    ownerName: ownerName,
    ownerEmail: ownerEmail,
    harvestDate: harvestDate,
    stage: stage,
    progress: progress,
    cycle: cycle,
    milestones: milestones,
    imageUri: imageUri,
    latitude: latitude,
    longitude: longitude,
  );
}

String? _plotImageFromJson(Map<String, dynamic> json) {
  for (final key in const ['imageUri', 'imageUrl', 'photoUri', 'photoUrl', 'coverImage']) {
    final value = json[key];
    if (value is String && value.trim().isNotEmpty) return value.trim();
  }
  final images = json['images'];
  if (images is List) {
    for (final value in images) {
      if (value is String && value.trim().isNotEmpty) return value.trim();
      if (value is Map) {
        for (final key in const ['url', 'uri', 'imageUrl', 'imageUri']) {
          final nested = value[key];
          if (nested is String && nested.trim().isNotEmpty) return nested.trim();
        }
      }
    }
  }
  return null;
}

/// What the farmer fills in on the publish flow.
class NewFarmerPlot {
  const NewFarmerPlot({
    required this.name,
    required this.crop,
    required this.area,
    required this.harvestDate,
    required this.place,
    required this.amount,
    required this.cycle,
    this.imageUri,
    this.latitude,
    this.longitude,
    this.accuracyMeters,
  });

  final String name;
  final String crop;
  final String area;
  final String harvestDate;
  final String place;
  final String amount;
  final String cycle;
  final String? imageUri;
  final double? latitude;
  final double? longitude;
  final int? accuracyMeters;
}
