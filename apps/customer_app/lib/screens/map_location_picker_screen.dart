import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:delivery_ui/delivery_ui.dart';
import '../providers/location_provider.dart';

/// Result returned when the user confirms a location on the map.
class MapPickResult {
  const MapPickResult({
    required this.address,
    required this.lat,
    required this.lng,
  });

  final String address;
  final double lat;
  final double lng;
}

// Here Geocoding API key — injected at build time via --dart-define=HERE_API_KEY=xxx.
// Empty when not configured; graceful degradation shows raw coordinates.
const _hereApiKey = String.fromEnvironment('HERE_API_KEY', defaultValue: '');

/// Full-screen map that lets the customer drop a pin and confirm a delivery
/// address via Here reverse geocoding.
class MapLocationPickerScreen extends ConsumerStatefulWidget {
  const MapLocationPickerScreen({super.key});

  @override
  ConsumerState<MapLocationPickerScreen> createState() =>
      _MapLocationPickerScreenState();
}

class _MapLocationPickerScreenState
    extends ConsumerState<MapLocationPickerScreen> {
  // Default: Tel Aviv city center
  static const _defaultCenter = LatLng(32.0853, 34.7818);
  static const _defaultZoom = 14.0;

  final MapController _mapController = MapController();

  LatLng _center = _defaultCenter;
  String? _address;
  bool _loading = false;
  bool _locating = false;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    // Seed map center from last known delivery location if available
    WidgetsBinding.instance.addPostFrameCallback((_) => _initCenter());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  /// Move to the last known GPS location, if available.
  void _initCenter() {
    final locAsync = ref.read(deliveryLocationProvider);
    // Use .when to safely extract the value from the AsyncValue
    final loc = locAsync.when(
      data: (d) => d,
      loading: () => null,
      error: (_, _) => null,
    );
    if (loc != null) {
      final latLng = LatLng(loc.lat, loc.lng);
      setState(() => _center = latLng);
      _mapController.move(latLng, _defaultZoom);
      _scheduleReverseGeocode(latLng);
    } else {
      // Trigger first geocode for default center
      _scheduleReverseGeocode(_defaultCenter);
    }
  }

  /// Debounce geocoding calls: wait 500 ms after the map stops moving.
  void _scheduleReverseGeocode(LatLng latLng) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      _reverseGeocode(latLng);
    });
  }

  Future<void> _reverseGeocode(LatLng latLng) async {
    setState(() {
      _loading = true;
      _address = null;
    });

    try {
      // Graceful degradation when API key is not configured
      if (_hereApiKey.isEmpty) {
        setState(() {
          _address =
              '${latLng.latitude.toStringAsFixed(5)}, '
              '${latLng.longitude.toStringAsFixed(5)}';
          _loading = false;
        });
        return;
      }

      final uri = Uri.parse(
        'https://revgeocode.search.hereapi.com/v1/revgeocode'
        '?at=${latLng.latitude},${latLng.longitude}'
        '&lang=he'
        '&apiKey=$_hereApiKey',
      );
      final client = HttpClient();
      final request = await client.getUrl(uri);
      final response = await request.close().timeout(const Duration(seconds: 5));
      final body = await response.transform(utf8.decoder).join();
      client.close();

      if (!context.mounted) return;

      final json = jsonDecode(body) as Map<String, dynamic>?;
      final items = json?['items'] as List?;
      final title = items?.firstOrNull?['title'] as String?;

      setState(() {
        _address = title ??
            '${latLng.latitude.toStringAsFixed(5)}, '
                '${latLng.longitude.toStringAsFixed(5)}';
        _loading = false;
      });
    } catch (e) {
      debugPrint('MapLocationPicker reverse geocode error: $e');
      if (!context.mounted) return;
      setState(() {
        // Fallback: show raw coordinates
        _address =
            '${latLng.latitude.toStringAsFixed(5)}, '
            '${latLng.longitude.toStringAsFixed(5)}';
        _loading = false;
      });
    }
  }

  /// Acquire GPS position and animate the map to it.
  Future<void> _goToMyLocation() async {
    setState(() => _locating = true);
    // Capture messenger before async gaps
    final messenger = ScaffoldMessenger.of(context);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!context.mounted) return;
        // TODO: extract to strings
        messenger.showSnackBar(
          const SnackBar(content: Text('שירות המיקום אינו זמין')),
        );
        setState(() => _locating = false);
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (!context.mounted) return;
        // TODO: extract to strings
        messenger.showSnackBar(
          const SnackBar(content: Text('אנא אפשר גישה למיקום בהגדרות')),
        );
        setState(() => _locating = false);
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        timeLimit: const Duration(seconds: 10),
      );
      if (!context.mounted) return;

      final latLng = LatLng(pos.latitude, pos.longitude);
      setState(() {
        _center = latLng;
        _locating = false;
      });
      _mapController.move(latLng, _defaultZoom);
      _scheduleReverseGeocode(latLng);
    } catch (e) {
      debugPrint('MapLocationPicker GPS error: $e');
      if (!context.mounted) return;
      setState(() => _locating = false);
      // TODO: extract to strings
      messenger.showSnackBar(
        const SnackBar(content: Text('לא הצלחנו לקבל את מיקומך')),
      );
    }
  }

  void _onConfirm() {
    final address = _address;
    if (address == null || _loading) return;
    Navigator.of(context).pop(
      MapPickResult(
        address: address,
        lat: _center.latitude,
        lng: _center.longitude,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        // TODO: extract to strings
        title: const Text('בחר מיקום'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          // TODO: extract to strings
          tooltip: 'סגור',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Stack(
        children: [
          // Full-screen map
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _center,
              initialZoom: _defaultZoom,
              onPositionChanged: (MapCamera camera, bool hasGesture) {
                if (hasGesture) {
                  final newCenter = camera.center;
                  setState(() => _center = newCenter);
                  _scheduleReverseGeocode(newCenter);
                }
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.delivery.customer_app',
              ),
            ],
          ),

          // Center pin — IgnorePointer so map gestures pass through
          Center(
            child: IgnorePointer(
              child: Padding(
                // Offset the pin icon upward so the tip lands at center
                padding: const EdgeInsetsDirectional.only(bottom: 48),
                child: Icon(
                  Icons.location_pin,
                  size: 48,
                  color: scheme.primary,
                ),
              ),
            ),
          ),

          // Bottom address card
          PositionedDirectional(
            bottom: 0,
            start: 0,
            end: 0,
            child: Container(
              margin: const EdgeInsetsDirectional.fromSTEB(
                DesignTokens.spacingMd,
                0,
                DesignTokens.spacingMd,
                DesignTokens.spacingLg,
              ),
              padding: const EdgeInsetsDirectional.all(DesignTokens.spacingLg),
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
                boxShadow: DesignTokens.cardShadow,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_loading)
                    const Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  else
                    Text(
                      // TODO: extract to strings
                      _address ?? 'מאתר כתובת...',
                      style: Theme.of(context).textTheme.bodyMedium,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  const SizedBox(height: DesignTokens.spacingMd),
                  FilledButton(
                    onPressed: (_loading || _address == null) ? null : _onConfirm,
                    // TODO: extract to strings
                    child: const Text('אישור'),
                  ),
                ],
              ),
            ),
          ),

          // My Location FAB — top-end corner
          PositionedDirectional(
            top: DesignTokens.spacingMd,
            end: DesignTokens.spacingMd,
            child: FloatingActionButton.small(
              heroTag: 'map_my_location_fab',
              // TODO: extract to strings
              tooltip: 'המיקום שלי',
              backgroundColor: scheme.surface,
              foregroundColor: scheme.primary,
              onPressed: _locating ? null : _goToMyLocation,
              child: _locating
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location),
            ),
          ),
        ],
      ),
    );
  }
}
