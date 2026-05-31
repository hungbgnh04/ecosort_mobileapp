import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/dropoff_points_hanoi.dart';

class MapScreen extends StatefulWidget {
  final String title;
  final String source;
  final String? initialWasteType;
  final String? scanId;
  final LatLng? initialLatLng;
  final bool highlightNearest;
  final bool autoOpenNearestIfSingleResult;

  const MapScreen({
    super.key,
    this.title = 'Điểm thu gom gần bạn',
    this.source = 'home',
    this.initialWasteType,
    this.scanId,
    this.initialLatLng,
    this.highlightNearest = true,
    this.autoOpenNearestIfSingleResult = false,
  });

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  static const LatLng _fallbackCenter = LatLng(21.0285, 105.8542);
  static const List<_WasteFilter> _filters = <_WasteFilter>[
    _WasteFilter(id: 'all', label: 'Tất cả'),
    _WasteFilter(id: 'recyclable', label: '♻️ Tái chế'),
    _WasteFilter(id: 'organic', label: '🌿 Hữu cơ'),
    _WasteFilter(id: 'hazardous', label: '⚠️ Nguy hại'),
    _WasteFilter(id: 'battery_electronic', label: '🔋 Pin / Điện tử'),
  ];

  GoogleMapController? _controller;
  bool _loading = true;
  bool _isLocating = false;
  String? _errorMessage;
  String _selectedFilter = 'all';
  String? _selectedPointId;
  String? _recommendedPointId;
  Position? _currentPosition;
  LocationPermission? _permission;
  List<_UiPoint> _points = const <_UiPoint>[];
  List<_UiPoint> _filtered = const <_UiPoint>[];
  Future<void>? _loadFuture;

  @override
  void initState() {
    super.initState();
    final incoming = widget.initialWasteType;
    if (incoming != null && _filters.any((f) => f.id == incoming)) {
      _selectedFilter = incoming;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadMapFlow();
    });
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _loadMapFlow() {
    final existing = _loadFuture;
    if (existing != null) return existing;
    final future = _loadMapFlowInternal();
    _loadFuture = future;
    future.whenComplete(() {
      if (identical(_loadFuture, future)) {
        _loadFuture = null;
      }
    });
    return future;
  }

  Future<void> _loadMapFlowInternal() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    final points = _loadCollectionPoints();
    final center = await _resolveLocation();
    final withDistance = _applyDistance(points, center);

    if (!mounted) return;
    setState(() {
      _points = withDistance;
      _loading = false;
    });

    _applyWasteFilter(_selectedFilter, animateCamera: true, force: true);
  }

  List<_UiPoint> _loadCollectionPoints() {
    return hanoiDropoffPoints
        .map(
          (p) => _UiPoint(
            id: p.id,
            name: p.name,
            address: p.address,
            phone: p.phone,
            hours: p.hours,
            acceptsNote: p.acceptsNote,
            latitude: p.latitude,
            longitude: p.longitude,
            supportedWasteTypes: p.supportedWasteTypes,
          ),
        )
        .toList(growable: false);
  }

  Future<LatLng> _resolveLocation() async {
    setState(() => _isLocating = true);
    try {
      final pos = await _checkAndRequestLocationPermission();
      if (pos != null) {
        _currentPosition = pos;
        return LatLng(pos.latitude, pos.longitude);
      }

      final lastKnown = await Geolocator.getLastKnownPosition();
      if (lastKnown != null) {
        _currentPosition = lastKnown;
        return LatLng(lastKnown.latitude, lastKnown.longitude);
      }

      return widget.initialLatLng ?? _fallbackCenter;
    } catch (_) {
      return widget.initialLatLng ?? _fallbackCenter;
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  Future<Position?> _checkAndRequestLocationPermission() async {
    var permission = await Geolocator.checkPermission();
    _permission = permission;

    // Already granted — skip the explanation dialog entirely.
    if (permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse) {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        _errorMessage = 'GPS đang tắt. Vui lòng bật GPS để xem vị trí của bạn.';
        return null;
      }
      return Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.medium,
      ).timeout(const Duration(seconds: 5));
    }

    if (permission == LocationPermission.deniedForever) {
      _errorMessage =
          'Quyền vị trí bị từ chối vĩnh viễn. Bật lại trong Cài đặt ứng dụng.';
      return null;
    }

    // First time / denied — show explanation once.
    if (!mounted) return null;
    final explain = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Dùng vị trí của bạn',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        content: const Text(
          'Cho phép truy cập vị trí để tìm điểm thu gom gần bạn nhất.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Để sau'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cho phép'),
          ),
        ],
      ),
    );

    if (explain != true) {
      _errorMessage = 'Chưa cấp quyền vị trí. Nhấn 📍 để thử lại.';
      return null;
    }

    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      _errorMessage = 'GPS đang tắt. Bật GPS và nhấn 📍 để thử lại.';
      return null;
    }

    permission = await Geolocator.requestPermission();
    _permission = permission;

    if (permission == LocationPermission.deniedForever) {
      _errorMessage =
          'Quyền vị trí bị từ chối vĩnh viễn. Bật lại trong Cài đặt ứng dụng.';
      return null;
    }
    if (permission == LocationPermission.denied) {
      _errorMessage = 'Chưa cấp quyền vị trí. Nhấn 📍 để thử lại.';
      return null;
    }

    return Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.medium,
    ).timeout(const Duration(seconds: 5));
  }

  List<_UiPoint> _applyDistance(List<_UiPoint> input, LatLng center) {
    return input
        .map(
          (p) => p.copyWith(
            distanceMeters: Geolocator.distanceBetween(
              center.latitude,
              center.longitude,
              p.latitude,
              p.longitude,
            ),
          ),
        )
        .toList(growable: false);
  }

  void _applyWasteFilter(
    String filter, {
    bool animateCamera = false,
    bool force = false,
  }) {
    if (!force && _selectedFilter == filter && _filtered.isNotEmpty) return;
    final filtered = filter == 'all'
        ? _points
        : _points
              .where((p) => p.supportedWasteTypes.contains(filter))
              .toList(growable: false);

    final sorted = filtered.toList()
      ..sort((a, b) {
        final aMatch =
            widget.initialWasteType != null &&
            a.supportedWasteTypes.contains(widget.initialWasteType);
        final bMatch =
            widget.initialWasteType != null &&
            b.supportedWasteTypes.contains(widget.initialWasteType);
        if (aMatch != bMatch) return aMatch ? -1 : 1;
        return a.distanceMeters.compareTo(b.distanceMeters);
      });

    setState(() {
      _selectedFilter = filter;
      _filtered = sorted;
      _recommendedPointId = widget.highlightNearest && sorted.isNotEmpty
          ? sorted.first.id
          : null;
      _selectedPointId = sorted.any((p) => p.id == _selectedPointId)
          ? _selectedPointId
          : (sorted.isNotEmpty ? sorted.first.id : null);
    });

    if (widget.autoOpenNearestIfSingleResult && sorted.length == 1) {
      _selectedPointId = sorted.first.id;
    }
    if (animateCamera) _fitToRelevantPoints();
  }

  Set<Marker> _buildMarkers() {
    return _filtered.map((p) {
      final selected = p.id == _selectedPointId;
      final recommended = p.id == _recommendedPointId;
      return Marker(
        markerId: MarkerId(p.id),
        position: LatLng(p.latitude, p.longitude),
        zIndexInt: selected ? 2 : (recommended ? 1 : 0),
        icon: BitmapDescriptor.defaultMarkerWithHue(
          _markerHueForPoint(p, selected: selected, recommended: recommended),
        ),
        infoWindow: InfoWindow(title: p.name, snippet: p.address),
        onTap: () {
          setState(() => _selectedPointId = p.id);
          _focusOnPoint(p);
        },
      );
    }).toSet();
  }

  double _markerHueForPoint(
    _UiPoint p, {
    required bool selected,
    required bool recommended,
  }) {
    if (selected) return BitmapDescriptor.hueAzure;
    if (recommended) return BitmapDescriptor.hueViolet;
    if (p.supportedWasteTypes.contains('hazardous')) {
      return BitmapDescriptor.hueRed;
    }
    if (p.supportedWasteTypes.contains('battery_electronic')) {
      return BitmapDescriptor.hueOrange;
    }
    if (p.supportedWasteTypes.contains('organic')) {
      return BitmapDescriptor.hueGreen;
    }
    return BitmapDescriptor.hueBlue;
  }

  Future<void> _focusOnPoint(_UiPoint point) async {
    await _controller?.animateCamera(
      CameraUpdate.newLatLngZoom(LatLng(point.latitude, point.longitude), 15.2),
    );
  }

  Future<void> _fitToRelevantPoints() async {
    if (_controller == null || _filtered.isEmpty) return;
    if (_filtered.length == 1) {
      await _focusOnPoint(_filtered.first);
      return;
    }
    double minLat = _filtered.first.latitude;
    double maxLat = _filtered.first.latitude;
    double minLng = _filtered.first.longitude;
    double maxLng = _filtered.first.longitude;

    for (final p in _filtered.skip(1)) {
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude;
      if (p.longitude > maxLng) maxLng = p.longitude;
    }

    await _controller!.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(minLat, minLng),
          northeast: LatLng(maxLat, maxLng),
        ),
        72,
      ),
    );
  }

  Future<void> _centerToUserLocation() async {
    if (_isLocating) return;
    // If we don't have a position yet, trigger the full location flow.
    if (_currentPosition == null) {
      await _loadMapFlow();
      return;
    }
    final p = _currentPosition!;
    await _controller?.animateCamera(
      CameraUpdate.newLatLngZoom(LatLng(p.latitude, p.longitude), 15.5),
    );
  }

  Future<void> _openDirections(_UiPoint point) async {
    final destination = '${point.latitude},${point.longitude}';
    final origin = _currentPosition == null
        ? ''
        : '&origin=${_currentPosition!.latitude},${_currentPosition!.longitude}';
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$destination$origin',
    );
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      final fallback = await launchUrl(uri, mode: LaunchMode.platformDefault);
      if (!fallback && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Không thể mở Google Maps.')),
        );
      }
    }
  }

  Future<void> _openPermissionSettings() async {
    await Geolocator.openAppSettings();
  }

  String _distanceLabel(double meters) {
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  _UiPoint? get _selectedPoint {
    for (final p in _filtered) {
      if (p.id == _selectedPointId) return p;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF2D1676);
    final center = _currentPosition == null
        ? (widget.initialLatLng ?? _fallbackCenter)
        : LatLng(_currentPosition!.latitude, _currentPosition!.longitude);
    final selected = _selectedPoint;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: _currentPosition != null
                ? 'Về vị trí của tôi'
                : 'Xác định vị trí',
            onPressed: _isLocating ? null : _centerToUserLocation,
            icon: _isLocating
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : Icon(
                    _currentPosition != null
                        ? Icons.my_location_rounded
                        : Icons.location_searching_rounded,
                    color: _currentPosition != null ? green : null,
                  ),
          ),
        ],
      ),
      body: Stack(
        children: [
          // ── Map ──────────────────────────────────────────────────────────
          Positioned.fill(
            child: GoogleMap(
              initialCameraPosition: CameraPosition(target: center, zoom: 13.5),
              markers: _buildMarkers(),
              myLocationEnabled: true,
              myLocationButtonEnabled: false,
              compassEnabled: true,
              mapToolbarEnabled: false,
              zoomControlsEnabled: false,
              minMaxZoomPreference: const MinMaxZoomPreference(11, 18),
              onMapCreated: (c) {
                _controller = c;
                _fitToRelevantPoints();
              },
            ),
          ),

          // ── Filter chips ─────────────────────────────────────────────────
          Positioned(
            top: 12,
            left: 0,
            right: 0,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  for (final f in _filters) ...[
                    _FilterChip(
                      label: f.label,
                      selected: _selectedFilter == f.id,
                      onTap: () => _applyWasteFilter(f.id, animateCamera: true),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
          ),

          // ── Error / permission banner ────────────────────────────────────
          if (_errorMessage != null)
            Positioned(
              top: 62,
              left: 12,
              right: 12,
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                elevation: 3,
                shadowColor: Colors.black.withValues(alpha: 0.12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.location_off_rounded,
                        size: 18,
                        color: Colors.orange,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (_permission == LocationPermission.deniedForever)
                        GestureDetector(
                          onTap: _openPermissionSettings,
                          child: const Padding(
                            padding: EdgeInsets.only(left: 8),
                            child: Text(
                              'Cài đặt',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF2D1676),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),

          // ── "Vị trí của tôi" badge (chỉ hiện khi đang locate hoặc khi có vị trí) ──
          if (_currentPosition != null)
            Positioned(
              bottom: 310,
              right: 14,
              child: FloatingActionButton.small(
                heroTag: 'fab_locate',
                onPressed: _centerToUserLocation,
                backgroundColor: Colors.white,
                foregroundColor: green,
                elevation: 4,
                tooltip: 'Về vị trí của tôi',
                child: const Icon(Icons.my_location_rounded),
              ),
            ),

          // ── Bottom sheet ─────────────────────────────────────────────────
          DraggableScrollableSheet(
            initialChildSize: 0.34,
            minChildSize: 0.16,
            maxChildSize: 0.75,
            builder: (context, scrollController) {
              return Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(22),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.10),
                      blurRadius: 24,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
                  children: [
                    // Drag handle
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Container(
                          width: 44,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                    ),

                    // Header
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: green.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.place_rounded,
                              color: Color(0xFF2D1676),
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${_filtered.length} điểm thu gom',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 15,
                                  ),
                                ),
                                Text(
                                  _currentPosition != null
                                      ? 'Sắp xếp theo khoảng cách gần nhất'
                                      : 'Bật GPS để sắp xếp theo khoảng cách',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF6B7280),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_loading)
                            const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                        ],
                      ),
                    ),

                    if (_loading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_filtered.isEmpty)
                      _EmptyState(
                        onShowAll: () =>
                            _applyWasteFilter('all', animateCamera: true),
                        onRetry: _loadMapFlow,
                      )
                    else ...[
                      if (selected != null) ...[
                        _DetailCard(
                          point: selected,
                          distanceLabel: _distanceLabel(
                            selected.distanceMeters,
                          ),
                          isRecommended: selected.id == _recommendedPointId,
                          onDirections: () => _openDirections(selected),
                          onTapPhone: selected.phone == null
                              ? null
                              : () async {
                                  final uri = Uri.parse(
                                    'tel:${selected.phone}',
                                  );
                                  await launchUrl(
                                    uri,
                                    mode: LaunchMode.externalApplication,
                                  );
                                },
                        ),
                        const SizedBox(height: 10),
                        const Divider(height: 1),
                        const SizedBox(height: 6),
                      ],
                      for (final p in _filtered)
                        _ListItem(
                          point: p,
                          selected: p.id == _selectedPointId,
                          recommended: p.id == _recommendedPointId,
                          distanceLabel: _distanceLabel(p.distanceMeters),
                          onTap: () {
                            setState(() => _selectedPointId = p.id);
                            _focusOnPoint(p);
                          },
                        ),
                    ],
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

// ─── Widgets ──────────────────────────────────────────────────────────────────

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF2D1676);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? green : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? green : Colors.black.withValues(alpha: 0.12),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: selected ? 0.10 : 0.06),
              blurRadius: selected ? 8 : 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 12.5,
            color: selected ? Colors.white : const Color(0xFF374151),
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final VoidCallback onShowAll;
  final VoidCallback onRetry;

  const _EmptyState({required this.onShowAll, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF2EFFA),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Không tìm thấy điểm thu gom phù hợp',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: onShowAll,
                icon: const Icon(Icons.layers_rounded, size: 16),
                label: const Text('Xem tất cả'),
              ),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Thử lại'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WasteFilter {
  final String id;
  final String label;
  const _WasteFilter({required this.id, required this.label});
}

class _UiPoint {
  final String id;
  final String name;
  final String address;
  final String? phone;
  final String hours;
  final String acceptsNote;
  final double latitude;
  final double longitude;
  final List<String> supportedWasteTypes;
  final double distanceMeters;

  const _UiPoint({
    required this.id,
    required this.name,
    required this.address,
    required this.phone,
    required this.hours,
    required this.acceptsNote,
    required this.latitude,
    required this.longitude,
    required this.supportedWasteTypes,
    this.distanceMeters = 0,
  });

  _UiPoint copyWith({double? distanceMeters}) {
    return _UiPoint(
      id: id,
      name: name,
      address: address,
      phone: phone,
      hours: hours,
      acceptsNote: acceptsNote,
      latitude: latitude,
      longitude: longitude,
      supportedWasteTypes: supportedWasteTypes,
      distanceMeters: distanceMeters ?? this.distanceMeters,
    );
  }
}

class _ListItem extends StatelessWidget {
  final _UiPoint point;
  final bool selected;
  final bool recommended;
  final String distanceLabel;
  final VoidCallback onTap;

  const _ListItem({
    required this.point,
    required this.selected,
    required this.recommended,
    required this.distanceLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF2D1676);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFF2EFFA) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? green.withValues(alpha: 0.6)
                : Colors.black.withValues(alpha: 0.07),
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: selected
                    ? green.withValues(alpha: 0.18)
                    : const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                _iconForWasteTypes(point.supportedWasteTypes),
                size: 20,
                color: selected ? green : const Color(0xFF6B7280),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          point.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                      if (recommended) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: green.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            'Gần nhất',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF2D1676),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    point.address,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF6B7280),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 82,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    distanceLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: selected ? green : Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    point.hours,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      color: Color(0xFF9CA3AF),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static IconData _iconForWasteTypes(List<String> types) {
    if (types.contains('hazardous')) return Icons.warning_amber_rounded;
    if (types.contains('battery_electronic')) {
      return Icons.battery_charging_full_rounded;
    }
    if (types.contains('organic')) return Icons.eco_rounded;
    if (types.contains('recyclable')) return Icons.recycling_rounded;
    return Icons.place_rounded;
  }
}

class _InfoChipLine extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool emphasized;

  const _InfoChipLine({
    required this.icon,
    required this.text,
    this.emphasized = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: const Color(0xFF6B7280)),
        const SizedBox(width: 4),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 220),
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: emphasized ? FontWeight.w700 : FontWeight.w600,
              color: emphasized
                  ? const Color(0xFF374151)
                  : const Color(0xFF6B7280),
            ),
          ),
        ),
      ],
    );
  }
}

class _DetailCard extends StatelessWidget {
  final _UiPoint point;
  final String distanceLabel;
  final bool isRecommended;
  final VoidCallback onDirections;
  final VoidCallback? onTapPhone;

  const _DetailCard({
    required this.point,
    required this.distanceLabel,
    required this.isRecommended,
    required this.onDirections,
    required this.onTapPhone,
  });

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF2D1676);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF2EFFA),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: green.withValues(alpha: 0.30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  point.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
              ),
              if (isRecommended) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: green.withValues(alpha: 0.20),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    '📍 Gần nhất',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      color: Color(0xFF2D1676),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              _InfoChipLine(icon: Icons.access_time_rounded, text: point.hours),
              _InfoChipLine(
                icon: Icons.straighten_rounded,
                text: distanceLabel,
                emphasized: true,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(
                Icons.location_on_rounded,
                size: 14,
                color: Color(0xFF6B7280),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  point.address,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(
                Icons.recycling_rounded,
                size: 14,
                color: Color(0xFF6B7280),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  point.supportedWasteTypes.join(' • '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF6B7280),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: onDirections,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: green,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.directions_rounded, size: 18),
                  label: const Text(
                    'Chỉ đường',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              if (onTapPhone != null) ...[
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: onTapPhone,
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: green.withValues(alpha: 0.5)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.call_rounded, size: 18),
                  label: const Text(
                    'Gọi',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
