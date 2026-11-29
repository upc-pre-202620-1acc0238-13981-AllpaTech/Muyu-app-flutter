import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../user_management/application/session_controller.dart';
import '../../user_management/domain/user.dart';
import '../domain/farmer_plot.dart';
import '../domain/farmer_plot_repository.dart';
import '../infrastructure/repositories/backend_farmer_plot_repository.dart';

/// The signed-in farmer's plots, loaded from the backend.
class FarmerPlotsController extends AsyncNotifier<List<FarmerPlot>> {
  @override
  Future<List<FarmerPlot>> build() async {
    final user = ref.watch(sessionProvider.select((session) => session.user));
    if (user == null) return const [];
    return _ownPlots(user);
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
  }

  /// Throws [PlotException] when the plot cannot be saved.
  Future<FarmerPlot> publish(NewFarmerPlot plot) async {
    final user = ref.read(sessionProvider).user;
    if (user == null) throw const PlotException(PlotFailure.sessionExpired);

    late final FarmerPlot created;
    try {
      final repository = ref.read(farmerPlotRepositoryProvider);
      // Ids are shared by all farmers, so the next one comes from a fresh list.
      final all = await repository.getAll(user.token);
      final nextId = all.fold<int>(0, (max, p) => p.id > max ? p.id : max) + 1;
      created = FarmerPlot(
        id: nextId,
        name: plot.name,
        crop: plot.crop,
        area: plot.area,
        harvestDate: plot.harvestDate,
        place: plot.place,
        stage: FarmerPlot.stagePublished,
        progress: 0,
        status: FarmerPlot.statusAvailable,
        amount: plot.amount,
        cycle: plot.cycle,
        milestones: FarmerPlot.fixedMilestones,
        ownerEmail: user.email,
        ownerName: user.displayName,
        publishedAt: DateTime.now().millisecondsSinceEpoch.toString(),
        imageUri: plot.imageUri,
        latitude: plot.latitude,
        longitude: plot.longitude,
        rawJson: {if (plot.accuracyMeters != null) 'accuracyMeters': plot.accuracyMeters},
      );
      await repository.save(user.token, created);
    } on PlotException catch (e) {
      _endSessionIfExpired(e);
      rethrow;
    }
    ref.invalidateSelf();
    return created;
  }

  Future<void> updatePlot(FarmerPlot plot) async {
    final user = ref.read(sessionProvider).user;
    if (user == null) throw const PlotException(PlotFailure.sessionExpired);
    try {
      await ref.read(farmerPlotRepositoryProvider).save(user.token, plot);
      state = AsyncData([
        for (final current in state.value ?? const <FarmerPlot>[])
          if (current.id == plot.id) plot else current,
      ]);
    } on PlotException catch (e) {
      _endSessionIfExpired(e);
      rethrow;
    }
  }

  Future<void> delete(int id) async {
    final user = ref.read(sessionProvider).user;
    if (user == null) throw const PlotException(PlotFailure.sessionExpired);
    try {
      await ref.read(farmerPlotRepositoryProvider).delete(user.token, id);
      state = AsyncData([
        for (final plot in state.value ?? const <FarmerPlot>[])
          if (plot.id != id) plot,
      ]);
    } on PlotException catch (e) {
      _endSessionIfExpired(e);
      rethrow;
    }
  }

  Future<List<FarmerPlot>> _ownPlots(User user) async {
    try {
      final plots = await ref.read(farmerPlotRepositoryProvider).getAll(user.token);
      return plots.where((plot) => plot.isOwnedBy(user.email)).toList()
        ..sort((a, b) => b.id.compareTo(a.id));
    } on PlotException catch (e) {
      _endSessionIfExpired(e);
      rethrow;
    }
  }

  void _endSessionIfExpired(PlotException e) {
    if (e.failure == PlotFailure.sessionExpired) ref.read(sessionProvider.notifier).logout();
  }
}

final farmerPlotsProvider = AsyncNotifierProvider<FarmerPlotsController, List<FarmerPlot>>(
  FarmerPlotsController.new,
  // The screen offers its own retry button.
  retry: (retryCount, error) => null,
);
