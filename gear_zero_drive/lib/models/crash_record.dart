enum CrashSide {
  front('Front Bumper'),
  frontLeft('Front-Left Fender'),
  frontRight('Front-Right Fender'),
  left('Left Door / Side'),
  right('Right Door / Side'),
  rearLeft('Rear-Left Quarter'),
  rearRight('Rear-Right Quarter'),
  rear('Rear Bumper');

  final String label;
  const CrashSide(this.label);
}

enum CrashObjectType {
  sameDirTraffic('Traffic Vehicle'),
  oncomingTraffic('Oncoming Vehicle'),
  leftBarrier('Left Curb / Guardrail'),
  rightBarrier('Right Curb / Guardrail');

  final String label;
  const CrashObjectType(this.label);
}

class CrashRecord {
  final String id;
  final DateTime timestamp;
  final CrashSide side;
  final CrashObjectType objectType;
  final String roadName;
  final double distanceMeters;
  final int laneNumber;
  final double impactSpeedKmh;
  final double damageAmount; // 0..100
  final double? latitude;
  final double? longitude;

  const CrashRecord({
    required this.id,
    required this.timestamp,
    required this.side,
    required this.objectType,
    required this.roadName,
    required this.distanceMeters,
    required this.laneNumber,
    required this.impactSpeedKmh,
    required this.damageAmount,
    this.latitude,
    this.longitude,
  });

  String get formattedLocation {
    final dist = '${distanceMeters.toStringAsFixed(0)}m';
    if (latitude != null && longitude != null) {
      return '$roadName ($dist, Lane $laneNumber • ${latitude!.toStringAsFixed(4)}, ${longitude!.toStringAsFixed(4)})';
    }
    return '$roadName ($dist • Lane $laneNumber)';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'timestamp': timestamp.toIso8601String(),
        'sideIndex': side.index,
        'objectIndex': objectType.index,
        'roadName': roadName,
        'distanceMeters': distanceMeters,
        'laneNumber': laneNumber,
        'impactSpeedKmh': impactSpeedKmh,
        'damageAmount': damageAmount,
        'latitude': latitude,
        'longitude': longitude,
      };

  factory CrashRecord.fromJson(Map<String, dynamic> json) {
    return CrashRecord(
      id: json['id'] as String? ?? '',
      timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ?? DateTime.now(),
      side: CrashSide.values[(json['sideIndex'] as int? ?? 0)
          .clamp(0, CrashSide.values.length - 1)],
      objectType: CrashObjectType.values[(json['objectIndex'] as int? ?? 0)
          .clamp(0, CrashObjectType.values.length - 1)],
      roadName: json['roadName'] as String? ?? 'Unknown Road',
      distanceMeters: (json['distanceMeters'] as num?)?.toDouble() ?? 0,
      laneNumber: json['laneNumber'] as int? ?? 1,
      impactSpeedKmh: (json['impactSpeedKmh'] as num?)?.toDouble() ?? 0,
      damageAmount: (json['damageAmount'] as num?)?.toDouble() ?? 10,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
    );
  }
}