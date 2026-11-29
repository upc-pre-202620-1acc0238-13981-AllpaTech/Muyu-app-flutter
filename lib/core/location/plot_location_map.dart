import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../../features/labor_execution/application/milestone_evidence_service.dart';
import '../../features/labor_execution/presentation/milestone_widgets.dart';
import '../../l10n/app_localizations.dart';
import '../designsystem/components/rounded_frame.dart';
import '../theme/muyu_colors.dart';
import '../theme/muyu_theme.dart';

class ResolvedPlace {
  const ResolvedPlace({
    required this.region,
    required this.province,
    required this.district,
    required this.address,
  });

  final String region;
  final String province;
  final String district;
  final String address;
}

/// GPS for the publish form: last fix first, then a short medium-accuracy wait.
Future<EvidenceLocation> requestPlotLocation() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw const EvidenceLocationException(LocationFailure.disabled);
  }
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
    throw const EvidenceLocationException(LocationFailure.denied);
  }

  final last = await Geolocator.getLastKnownPosition();
  if (last != null && DateTime.now().difference(last.timestamp) < const Duration(minutes: 2)) {
    return EvidenceLocation(
      latitude: last.latitude,
      longitude: last.longitude,
      accuracyMeters: last.accuracy.round(),
    );
  }

  try {
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium,
        timeLimit: Duration(seconds: 8),
      ),
    );
    return EvidenceLocation(
      latitude: position.latitude,
      longitude: position.longitude,
      accuracyMeters: position.accuracy.round(),
    );
  } on Exception {
    if (last != null) {
      return EvidenceLocation(
        latitude: last.latitude,
        longitude: last.longitude,
        accuracyMeters: last.accuracy.round(),
      );
    }
    throw const EvidenceLocationException(LocationFailure.unavailable);
  }
}

/// Fills region / province / district / address like Kotlin `reverseGeocode`.
Future<ResolvedPlace?> reverseGeocode(double latitude, double longitude) async {
  final fromMeteo = await _openMeteoPlace(latitude, longitude);
  if (fromMeteo != null) return fromMeteo;
  return _nominatimPlace(latitude, longitude);
}

Future<ResolvedPlace?> _openMeteoPlace(double latitude, double longitude) async {
  try {
    final uri = Uri.https('geocoding-api.open-meteo.com', '/v1/reverse', {
      'latitude': '$latitude',
      'longitude': '$longitude',
      'language': 'es',
      'format': 'json',
    });
    final response = await http.get(uri).timeout(const Duration(seconds: 5));
    if (response.statusCode != 200) return null;
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final results = json['results'] as List<dynamic>? ?? const [];
    if (results.isEmpty) return null;
    final first = results.first as Map<String, dynamic>;
    final region = '${first['admin1'] ?? ''}'.trim();
    final province = '${first['admin2'] ?? ''}'.trim().ifBlank(region);
    final district = '${first['admin3'] ?? first['name'] ?? ''}'.trim().ifBlank(province);
    final address = '${first['name'] ?? ''}'.trim();
    if (region.isEmpty && province.isEmpty && district.isEmpty && address.isEmpty) return null;
    return ResolvedPlace(region: region, province: province, district: district, address: address);
  } on Exception {
    return null;
  }
}

Future<ResolvedPlace?> _nominatimPlace(double latitude, double longitude) async {
  try {
    final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
      'lat': '$latitude',
      'lon': '$longitude',
      'format': 'jsonv2',
      'accept-language': 'es',
    });
    final response = await http
        .get(uri, headers: const {'User-Agent': 'MuyuApp/1.0 (plot location)'})
        .timeout(const Duration(seconds: 5));
    if (response.statusCode != 200) return null;
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final address = json['address'] as Map<String, dynamic>? ?? const {};
    final region = '${address['state'] ?? address['region'] ?? ''}'.trim();
    final province = '${address['county'] ?? address['province'] ?? address['state_district'] ?? ''}'
        .trim()
        .ifBlank(region);
    final district =
        '${address['city'] ?? address['town'] ?? address['village'] ?? address['suburb'] ?? ''}'
            .trim()
            .ifBlank(province);
    final line = [
      address['road'],
      address['neighbourhood'],
    ].whereType<String>().where((part) => part.trim().isNotEmpty).join(', ');
    if (region.isEmpty && province.isEmpty && district.isEmpty && line.isEmpty) return null;
    return ResolvedPlace(region: region, province: province, district: district, address: line);
  } on Exception {
    return null;
  }
}

extension on String {
  String ifBlank(String? fallback) => trim().isEmpty ? (fallback ?? '').trim() : this;
}

bool get _canEmbedMap {
  if (kIsWeb) return false;
  return Platform.isAndroid || Platform.isIOS;
}

/// Kotlin treats positive GPS as northern/eastern and flips to Peru (S/W).
double _mapCoord(double value) => value > 0 ? -value : value;

String _osmEmbedUrl(double latitude, double longitude) {
  final realLat = _mapCoord(latitude);
  final realLng = _mapCoord(longitude);
  const delta = 0.005;
  final minLng = realLng - delta;
  final minLat = realLat - delta;
  final maxLng = realLng + delta;
  final maxLat = realLat + delta;
  return 'https://www.openstreetmap.org/export/embed.html'
      '?bbox=$minLng%2C$minLat%2C$maxLng%2C$maxLat'
      '&layer=mapnik&marker=$realLat%2C$realLng';
}

/// Same preview as Kotlin `PlotLocationMap`: OSM **embed** in a WebView
/// (allowed), not raw `tile.openstreetmap.org` (blocked).
class PlotLocationMap extends StatefulWidget {
  const PlotLocationMap({super.key, required this.latitude, required this.longitude});

  final double? latitude;
  final double? longitude;

  @override
  State<PlotLocationMap> createState() => _PlotLocationMapState();
}

class _PlotLocationMapState extends State<PlotLocationMap> {
  WebViewController? _web;
  String? _loadedUrl;
  bool _embedBlocked = false;

  @override
  void initState() {
    super.initState();
    _syncWebView();
  }

  @override
  void didUpdateWidget(covariant PlotLocationMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.latitude != widget.latitude || oldWidget.longitude != widget.longitude) {
      _syncWebView();
    }
  }

  Future<void> _markBlocked() async {
    if (!mounted || _embedBlocked) return;
    setState(() => _embedBlocked = true);
  }

  void _syncWebView() {
    final lat = widget.latitude;
    final lng = widget.longitude;
    if (!_canEmbedMap || lat == null || lng == null) return;
    final url = _osmEmbedUrl(lat, lng);
    if (url == _loadedUrl) return;
    _loadedUrl = url;
    _embedBlocked = false;
    final controller = _web ??= WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0x00000000))
      ..setUserAgent(
        'Mozilla/5.0 (Linux; Android 10; Mobile) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/114.0.0.0 Mobile Safari/537.36',
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (loaded) async {
            final title = await _web?.getTitle();
            if (title != null && title.toLowerCase().contains('blocked')) {
              await _markBlocked();
            }
          },
          onWebResourceError: (_) {},
        ),
      );
    final platform = controller.platform;
    if (platform is AndroidWebViewController) {
      platform.setUseWideViewPort(true);
      platform.setMixedContentMode(MixedContentMode.alwaysAllow);
    }
    controller.loadRequest(Uri.parse(url));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lat = widget.latitude;
    final lng = widget.longitude;
    final web = _web;
    return RoundedFrame(
      height: 186,
      radius: 20,
      borderWidth: 1.5,
      borderColor: MuyuColors.forest,
      fill: const Color(0xFFD7E8C8),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/publish_map.jpg',
            fit: BoxFit.cover,
            semanticLabel: l10n.publishMap,
            errorBuilder: (_, _, _) => const ColoredBox(color: Color(0xFFD7E8C8)),
          ),
          if (web != null && !_embedBlocked) WebViewWidget(controller: web),
          if (lat == null || lng == null)
            const Center(child: Icon(Icons.location_on, size: 32, color: MuyuColors.forest))
          else
            Positioned(
              left: 12,
              top: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 4)],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.place, size: 16, color: MuyuColors.forest),
                    const SizedBox(width: 6),
                    Text(
                      formatCoordinates(lat, lng),
                      style: const TextStyle(
                        fontFamily: MuyuFonts.urbanist,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
