import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class MapScreen extends StatefulWidget {
  final String title;
  final double lat;
  final double lng;
  final String? subtitle;

  const MapScreen({
    super.key,
    required this.title,
    required this.lat,
    required this.lng,
    this.subtitle,
  });

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  GoogleMapController? _controller;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final target = LatLng(widget.lat, widget.lng);
    final marker = Marker(
      markerId: const MarkerId('nearest'),
      position: target,
      infoWindow: InfoWindow(title: widget.title, snippet: widget.subtitle),
    );

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: GoogleMap(
        initialCameraPosition: CameraPosition(target: target, zoom: 15),
        markers: {marker},
        myLocationEnabled: false,
        myLocationButtonEnabled: false,
        compassEnabled: false,
        mapToolbarEnabled: false,
        zoomControlsEnabled: false,
        trafficEnabled: false,
        buildingsEnabled: false,
        tiltGesturesEnabled: false,
        rotateGesturesEnabled: false,
        minMaxZoomPreference: const MinMaxZoomPreference(12, 18),
        onMapCreated: (c) => _controller = c,
      ),
    );
  }
}
