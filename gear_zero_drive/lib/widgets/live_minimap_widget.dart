import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../core/theme/app_theme.dart';

class LiveMinimapWidget extends StatefulWidget {
  final LatLng currentPosition;
  final List<LatLng> routePoints;
  final String roadName;

  const LiveMinimapWidget({
    super.key,
    required this.currentPosition,
    required this.routePoints,
    required this.roadName,
  });

  @override
  State<LiveMinimapWidget> createState() => _LiveMinimapWidgetState();
}

class _LiveMinimapWidgetState extends State<LiveMinimapWidget> {
  final MapController _mapController = MapController();
  LatLng? _lastMovedTo;

  @override
  void didUpdateWidget(covariant LiveMinimapWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final pos = widget.currentPosition;
    if (_lastMovedTo == null ||
        (_lastMovedTo!.latitude - pos.latitude).abs() > 0.00005 ||
        (_lastMovedTo!.longitude - pos.longitude).abs() > 0.00005) {
      _lastMovedTo = pos;
      try {
        _mapController.move(pos, 16.0);
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 122,
      height: 108,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.accentBlue.withValues(alpha: 0.7), width: 1.4),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 8,
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          IgnorePointer(
            child: ColorFiltered(
              // Dark cockpit tint on OSM tiles
              colorFilter: const ColorFilter.matrix(<double>[
                -0.8, 0, 0, 0, 215,
                0, -0.8, 0, 0, 225,
                0, 0, -0.75, 0, 240,
                0, 0, 0, 1, 0,
              ]),
              child: FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: widget.currentPosition,
                  initialZoom: 16.0,
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.gearzero.drive',
                  ),
                  if (widget.routePoints.length >= 2)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: widget.routePoints,
                          strokeWidth: 3.0,
                          color: AppTheme.accentBlue,
                        ),
                      ],
                    ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: widget.currentPosition,
                        width: 16,
                        height: 16,
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppTheme.emerald,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              color: AppTheme.bgDark.withValues(alpha: 0.85),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              child: Text(
                widget.roadName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.accentBlue,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}