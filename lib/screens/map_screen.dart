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
    _WasteFilter(id: 'recyclable', label: 'Tái chế'),
    _WasteFilter(id: 'organic', label: 'Hữu cơ'),
    _WasteFilter(id: 'hazardous', label: 'Nguy hại'),
    _WasteFilter(id: 'battery_electronic', label: 'Pin / điện tử'),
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

  Future<void> _loadMapFlow() async {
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

    _applyWasteFilter(_selectedFilter, animateCamera: true);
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
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Đang dùng vị trí gần nhất đã biết.')),
          );
        }
        return LatLng(lastKnown.latitude, lastKnown.longitude);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Không thể xác định vị trí hiện tại.')),
        );
      }
      return widget.initialLatLng ?? _fallbackCenter;
    } catch (_) {
      return widget.initialLatLng ?? _fallbackCenter;
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  Future<Position?> _checkAndRequestLocationPermission() async {
    final explain = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        title: const Text('Quyền vị trí'),
        content: const Text(
          'Cho phép truy cập vị trí để tìm điểm thu gom gần bạn chính xác hơn.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Để sau')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Cho phép')),
        ],
      ),
    );

    if (explain != true) {
      _errorMessage =
          'Không thể lấy vị trí hiện tại. Vui lòng bật quyền vị trí để xem điểm gần bạn chính xác hơn.';
      return null;
    }

    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      _errorMessage = 'Thiết bị đang tắt GPS. Đang dùng vùng mặc định.';
      return null;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    _permission = permission;

    if (permission == LocationPermission.deniedForever) {
      _errorMessage =
          'Bạn đã tắt quyền vị trí. Hãy bật lại trong Cài đặt để dùng tính năng tìm điểm thu gom gần bạn.';
      return null;
    }
    if (permission == LocationPermission.denied) {
      _errorMessage =
          'Không thể lấy vị trí hiện tại. Vui lòng bật quyền vị trí để xem điểm gần bạn chính xác hơn.';
      return null;
    }

    return Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.medium);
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

  void _applyWasteFilter(String filter, {bool animateCamera = false}) {
    final filtered = filter == 'all'
        ? _points
        : _points.where((p) => p.supportedWasteTypes.contains(filter)).toList(growable: false);

    final sorted = filtered.toList()
      ..sort((a, b) {
        final aMatch = widget.initialWasteType != null && a.supportedWasteTypes.contains(widget.initialWasteType);
        final bMatch = widget.initialWasteType != null && b.supportedWasteTypes.contains(widget.initialWasteType);
        if (aMatch != bMatch) return aMatch ? -1 : 1;
        return a.distanceMeters.compareTo(b.distanceMeters);
      });

    setState(() {
      _selectedFilter = filter;
      _filtered = sorted;
      _recommendedPointId = widget.highlightNearest && sorted.isNotEmpty ? sorted.first.id : null;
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
    final markers = _filtered.map((p) {
      final selected = p.id == _selectedPointId;
      final recommended = p.id == _recommendedPointId;
      return Marker(
        markerId: MarkerId(p.id),
        position: LatLng(p.latitude, p.longitude),
        zIndexInt: selected ? 2 : (recommended ? 1 : 0),
        icon: BitmapDescriptor.defaultMarkerWithHue(_markerHueForPoint(p, selected: selected, recommended: recommended)),
        onTap: () {
          setState(() => _selectedPointId = p.id);
          _focusOnPoint(p);
        },
      );
    }).toSet();

    final me = _currentPosition;
    if (me != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('my_current_location'),
          position: LatLng(me.latitude, me.longitude),
          zIndexInt: 3,
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueCyan),
          infoWindow: const InfoWindow(title: 'Vị trí của tôi hiện tại'),
        ),
      );
    }
    return markers;
  }

  double _markerHueForPoint(_UiPoint p, {required bool selected, required bool recommended}) {
    if (selected) return BitmapDescriptor.hueAzure;
    if (recommended) return BitmapDescriptor.hueViolet;
    if (p.supportedWasteTypes.contains('hazardous')) return BitmapDescriptor.hueRed;
    if (p.supportedWasteTypes.contains('battery_electronic')) return BitmapDescriptor.hueOrange;
    if (p.supportedWasteTypes.contains('organic')) return BitmapDescriptor.hueGreen;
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
        64,
      ),
    );
  }

  Future<void> _centerToUserLocation() async {
    final p = _currentPosition;
    if (p == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Chưa có vị trí hiện tại để định vị lại.')),
      );
      return;
    }
    await _controller?.animateCamera(
      CameraUpdate.newLatLngZoom(LatLng(p.latitude, p.longitude), 15.2),
    );
  }

  Future<void> _openDirections(_UiPoint point) async {
    final destination = '${point.latitude},${point.longitude}';
    final origin = _currentPosition == null
        ? ''
        : '&origin=${_currentPosition!.latitude},${_currentPosition!.longitude}';
    final uri = Uri.parse('https://www.google.com/maps/dir/?api=1&destination=$destination$origin');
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

  String get _myLocationText {
    if (_isLocating) return 'Vị trí của tôi hiện tại: Đang xác định...';
    final me = _currentPosition;
    if (me == null) return 'Vị trí của tôi hiện tại: Chưa xác định';
    return 'Vị trí của tôi hiện tại: ${me.latitude.toStringAsFixed(5)}, ${me.longitude.toStringAsFixed(5)}';
  }

  @override
  Widget build(BuildContext context) {
    final center = _currentPosition == null
        ? (widget.initialLatLng ?? _fallbackCenter)
        : LatLng(_currentPosition!.latitude, _currentPosition!.longitude);
    final selected = _selectedPoint;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'Định vị lại',
            onPressed: _isLocating ? null : _centerToUserLocation,
            icon: _isLocating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location_rounded),
          ),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: GoogleMap(
              initialCameraPosition: CameraPosition(target: center, zoom: 13.5),
              markers: _buildMarkers(),
              myLocationEnabled: _currentPosition != null,
              myLocationButtonEnabled: false,
              compassEnabled: false,
              mapToolbarEnabled: false,
              zoomControlsEnabled: false,
              minMaxZoomPreference: const MinMaxZoomPreference(11, 18),
              onMapCreated: (c) {
                _controller = c;
                _fitToRelevantPoints();
              },
            ),
          ),
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final f in _filters) ...[
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(f.label),
                        selected: _selectedFilter == f.id,
                        onSelected: (_) => _applyWasteFilter(f.id, animateCamera: true),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Positioned(
            top: 62,
            left: 12,
            right: 12,
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              elevation: 1,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  children: [
                    const Icon(Icons.my_location_rounded, size: 18, color: Color(0xFF1976D2)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _myLocationText,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_errorMessage != null)
            Positioned(
              top: 112,
              left: 12,
              right: 12,
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, size: 18),
                      const SizedBox(width: 8),
                      Expanded(child: Text(_errorMessage!, style: const TextStyle(fontSize: 12.5))),
                      if (_permission == LocationPermission.deniedForever)
                        TextButton(onPressed: _openPermissionSettings, child: const Text('Mở cài đặt')),
                    ],
                  ),
                ),
              ),
            ),
          DraggableScrollableSheet(
            initialChildSize: 0.34,
            minChildSize: 0.24,
            maxChildSize: 0.72,
            builder: (context, scrollController) {
              return Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 20),
                  children: [
                    Center(
                      child: Container(
                        width: 46,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${_filtered.length} điểm thu gom • nguồn: ${widget.source}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    if (_loading)
                      const Padding(
                        padding: EdgeInsets.all(20),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_filtered.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEAF3ED),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Chưa tìm thấy điểm thu gom phù hợp gần bạn',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              children: [
                                OutlinedButton(
                                  onPressed: () => _applyWasteFilter('all', animateCamera: true),
                                  child: const Text('Xem tất cả loại rác'),
                                ),
                                OutlinedButton(onPressed: _loadMapFlow, child: const Text('Thử lại')),
                              ],
                            ),
                          ],
                        ),
                      )
                    else ...[
                      if (selected != null)
                        _DetailCard(
                          point: selected,
                          distanceLabel: _distanceLabel(selected.distanceMeters),
                          isRecommended: selected.id == _recommendedPointId,
                          onDirections: () => _openDirections(selected),
                          onTapPhone: selected.phone == null
                              ? null
                              : () async {
                                  final uri = Uri.parse('tel:${selected.phone}');
                                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                                },
                        ),
                      const SizedBox(height: 8),
                      for (final p in _filtered)
                        _ListItem(
                          point: p,
                          selected: p.id == _selectedPointId,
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
  final String distanceLabel;
  final VoidCallback onTap;

  const _ListItem({
    required this.point,
    required this.selected,
    required this.distanceLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: selected ? const Color(0xFFEAF3ED) : null,
      child: ListTile(
        onTap: onTap,
        title: Text(point.name, style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text('${point.address}\nNhận: ${point.supportedWasteTypes.join(', ')}'),
        isThreeLine: true,
        trailing: Text(distanceLabel, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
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
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF3ED),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(point.name, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
              ),
              if (isRecommended)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF19E35A).withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text('Gần nhất', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text('$distanceLabel • ${point.hours}'),
          const SizedBox(height: 4),
          Text(point.address, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text('Nhận: ${point.supportedWasteTypes.join(', ')}'),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: onDirections,
                  icon: const Icon(Icons.directions_rounded),
                  label: const Text('Chỉ đường'),
                ),
              ),
              if (onTapPhone != null) ...[
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: onTapPhone,
                  icon: const Icon(Icons.call),
                  label: const Text('Gọi'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
