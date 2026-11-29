import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/farmer_plot.dart';

/// Device copy of plots the backend PUT may ignore (same user as owner and
/// merchant). Kotlin keeps this in `BackendStateStore`; Flutter otherwise
/// would show a funded plot only for the merchant until the next GET.
class MobilePlotCache {
  MobilePlotCache(this._prefs);

  static const _key = 'mobile_plot_overrides';

  final SharedPreferences _prefs;

  Future<void> remember(FarmerPlot plot) async {
    final overlays = _read();
    overlays['${plot.id}'] = plot.toJson();
    await _prefs.setString(_key, jsonEncode(overlays));
  }

  Future<void> forget(int id) async {
    final overlays = _read()..remove('$id');
    await _prefs.setString(_key, jsonEncode(overlays));
  }

  List<FarmerPlot> apply(List<FarmerPlot> remote) {
    final overlays = _read();
    var dirty = false;
    final merged = <FarmerPlot>[];
    for (final plot in remote) {
      final raw = overlays['${plot.id}'];
      if (raw is! Map) {
        merged.add(plot);
        continue;
      }
      final local = FarmerPlot.fromJson(Map<String, dynamic>.from(raw));
      if (plot.isFunded) {
        overlays.remove('${plot.id}');
        dirty = true;
        merged.add(plot);
        continue;
      }
      merged.add(local.isFunded ? local : plot);
    }
    if (dirty) {
      _prefs.setString(_key, jsonEncode(overlays));
    }
    return merged;
  }

  Map<String, dynamic> _read() {
    final raw = _prefs.getString(_key);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? Map<String, dynamic>.from(decoded) : {};
    } on FormatException {
      return {};
    }
  }
}
