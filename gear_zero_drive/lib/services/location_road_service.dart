import 'dart:convert';
import 'dart:math';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import '../models/lesson_route.dart';

class LiveRoadBundle {
  final LatLng origin;
  final String areaTitle;
  final List<RoadSegment> segments;
  final List<LatLng> polylinePoints;
  final bool isLiveOsmData;

  const LiveRoadBundle({
    required this.origin,
    required this.areaTitle,
    required this.segments,
    required this.polylinePoints,
    required this.isLiveOsmData,
  });
}

class LocationRoadService {
  static const LatLng _fallbackOrigin = LatLng(23.0225, 72.5714);

  Future<LatLng> fetchUserLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return _fallbackOrigin;

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return _fallbackOrigin;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      );
      return LatLng(pos.latitude, pos.longitude);
    } catch (_) {
      return _fallbackOrigin;
    }
  }

  /// Queries OpenStreetMap Overpass API for real drivable roads around the user
  Future<LiveRoadBundle> loadNearbyFreeDriveRoads() async {
    final origin = await fetchUserLocation();

    final query = '''
[out:json][timeout:10];
(
  way["highway"~"motorway|trunk|primary|secondary|tertiary|residential"](around:900,${origin.latitude},${origin.longitude});
);
out tags geom;
''';

    try {
      final response = await http
          .post(
            Uri.parse('https://overpass-api.de/api/interpreter'),
            headers: {
              'Content-Type': 'application/x-www-form-urlencoded',
              'User-Agent': 'GearZeroDriveFlutter/1.0',
            },
            body: {'data': query},
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        final elements = (decoded['elements'] as List<dynamic>? ?? []);
        final bundle = _parseOsmElements(origin, elements);
        if (bundle.segments.length >= 20) {
          return bundle;
        }
      }
    } catch (_) {
      // Fall back gracefully if offline or Overpass rate-limited
    }

    return _buildFallbackBundle(origin);
  }

  LiveRoadBundle _parseOsmElements(LatLng origin, List<dynamic> elements) {
    final List<RoadSegment> segments = [];
    final List<LatLng> polyline = [];
    String primaryAreaName = 'Local Street Network';
    int segIndex = 0;

    for (final raw in elements) {
      if (raw is! Map) continue;
      final rawMap = Map<String, dynamic>.from(raw);
      final geom = rawMap['geometry'] as List<dynamic>?;
      if (geom == null || geom.length < 3) continue;

      final tagsRaw = rawMap['tags'];
      final tags = tagsRaw is Map
          ? Map<String, dynamic>.from(tagsRaw)
          : <String, dynamic>{};

      final roadName = (tags['name'] as String?)?.trim().isNotEmpty == true
          ? tags['name'] as String
          : _friendlyRoadName(tags['highway'] as String?);
      if (primaryAreaName == 'Local Street Network' && tags['name'] != null) {
        primaryAreaName = roadName;
      }

      final speedLimit = _parseSpeedLimit(
        tags['maxspeed'] as String?,
        tags['highway'] as String?,
      );
      final lanes = int.tryParse('${tags['lanes'] ?? ''}')?.clamp(2, 6) ?? 4;

      final pts = <LatLng>[];
      for (final g in geom) {
        if (g is Map) {
          final lat = g['lat'];
          final lon = g['lon'];
          if (lat is num && lon is num) {
            pts.add(LatLng(lat.toDouble(), lon.toDouble()));
          }
        }
      }

      for (int i = 1; i < pts.length - 1; i++) {
        final b1 = _bearing(pts[i - 1], pts[i]);
        final b2 = _bearing(pts[i], pts[i + 1]);
        double delta = b2 - b1;
        while (delta > 180) {
          delta -= 360;
        }
        while (delta < -180) {
          delta += 360;
        }

        // Convert real map bearing change into smooth 2.5D road curvature
        final curve = (delta / 55.0).clamp(-0.95, 0.95);
        String? instruction;
        if (delta > 28) {
          instruction = 'Turn Right onto $roadName';
        } else if (delta < -28) {
          instruction = 'Turn Left onto $roadName';
        } else {
          instruction = 'Proceed Straight • $roadName';
        }

        // Expand each real GPS vertex into 4 smooth driving segments (~40m)
        for (int sub = 0; sub < 4; sub++) {
          segments.add(
            RoadSegment(
              index: segIndex++,
              curve: curve * (sub == 1 || sub == 2 ? 1.0 : 0.45),
              slope: 0.0,
              roadName: roadName,
              speedLimitKmh: speedLimit,
              laneCount: lanes,
              latitude: pts[i].latitude,
              longitude: pts[i].longitude,
              turnInstruction: instruction,
            ),
          );
        }
        polyline.add(pts[i]);
        if (segments.length >= 260) break;
      }
      if (segments.length >= 260) break;
    }

    return LiveRoadBundle(
      origin: origin,
      areaTitle: primaryAreaName,
      segments: segments,
      polylinePoints: polyline.isEmpty ? [origin] : polyline,
      isLiveOsmData: true,
    );
  }

  LiveRoadBundle _buildFallbackBundle(LatLng origin) {
    final List<RoadSegment> segments = [];
    final List<LatLng> polyline = [];
    final names = [
      'Central Ring Road',
      'Civic Boulevard',
      'Parkway Avenue',
      'Riverfront Drive',
    ];

    double lat = origin.latitude;
    double lng = origin.longitude;

    for (int i = 0; i < 200; i++) {
      final wave = sin(i * 0.08) * 0.55;
      final roadName = names[(i ~/ 50) % names.length];
      lat += 0.00018 * cos(wave);
      lng += 0.00018 * sin(wave);
      polyline.add(LatLng(lat, lng));

      segments.add(
        RoadSegment(
          index: i,
          curve: wave,
          slope: sin(i * 0.05) * 0.18,
          roadName: roadName,
          speedLimitKmh: i > 100 ? 70 : 50,
          laneCount: 4,
          latitude: lat,
          longitude: lng,
          turnInstruction: wave > 0.25
              ? 'Curve Right • $roadName'
              : wave < -0.25
                  ? 'Curve Left • $roadName'
                  : 'Proceed Straight • $roadName',
        ),
      );
    }

    return LiveRoadBundle(
      origin: origin,
      areaTitle: 'GPS Simulated Loop',
      segments: segments,
      polylinePoints: polyline,
      isLiveOsmData: false,
    );
  }

  double _bearing(LatLng a, LatLng b) {
    final lat1 = a.latitude * pi / 180;
    final lat2 = b.latitude * pi / 180;
    final dLon = (b.longitude - a.longitude) * pi / 180;
    final y = sin(dLon) * cos(lat2);
    final x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon);
    return (atan2(y, x) * 180 / pi + 360) % 360;
  }

  int _parseSpeedLimit(String? rawMaxSpeed, String? highway) {
    if (rawMaxSpeed != null) {
      final digits = RegExp(r'\d+').firstMatch(rawMaxSpeed)?.group(0);
      if (digits != null) {
        final parsed = int.tryParse(digits);
        if (parsed != null && parsed >= 20 && parsed <= 120) return parsed;
      }
    }
    return switch (highway) {
      'motorway' || 'trunk' => 80,
      'primary' => 60,
      'secondary' => 50,
      _ => 40,
    };
  }

  String _friendlyRoadName(String? highway) {
    return switch (highway) {
      'motorway' || 'trunk' => 'Express Highway',
      'primary' => 'Main City Arterial',
      'secondary' => 'District Avenue',
      'tertiary' => 'Connector Road',
      _ => 'Neighborhood Street',
    };
  }
}