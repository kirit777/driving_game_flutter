import 'crash_record.dart';

class DriveSessionResult {
  final String id;
  final String routeId;
  final String routeTitle;
  final String stageLabel;
  final DateTime completedAt;
  final int totalScore; // 0..100
  final double elapsedSeconds;
  final double distanceMeters;
  final int engineStalls;
  final int gearShifts;
  final int gearShiftingScore;
  final int clutchControlScore;
  final int brakingScore;
  final int laneSafetyScore;
  final double totalDamagePercent;
  final List<CrashRecord> crashes;
  final String instructorTip;

  const DriveSessionResult({
    required this.id,
    required this.routeId,
    required this.routeTitle,
    required this.stageLabel,
    required this.completedAt,
    required this.totalScore,
    required this.elapsedSeconds,
    required this.distanceMeters,
    required this.engineStalls,
    required this.gearShifts,
    required this.gearShiftingScore,
    required this.clutchControlScore,
    required this.brakingScore,
    required this.laneSafetyScore,
    required this.totalDamagePercent,
    required this.crashes,
    required this.instructorTip,
  });

  bool get passed => totalScore >= 60 && totalDamagePercent < 100;

  int get stars {
    if (totalScore >= 90) return 5;
    if (totalScore >= 80) return 4;
    if (totalScore >= 70) return 3;
    if (totalScore >= 60) return 2;
    return 1;
  }

  String get formattedTime {
    final mins = (elapsedSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (elapsedSeconds % 60).toStringAsFixed(1).padLeft(4, '0');
    return '$mins:$secs';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'routeId': routeId,
        'routeTitle': routeTitle,
        'stageLabel': stageLabel,
        'completedAt': completedAt.toIso8601String(),
        'totalScore': totalScore,
        'elapsedSeconds': elapsedSeconds,
        'distanceMeters': distanceMeters,
        'engineStalls': engineStalls,
        'gearShifts': gearShifts,
        'gearShiftingScore': gearShiftingScore,
        'clutchControlScore': clutchControlScore,
        'brakingScore': brakingScore,
        'laneSafetyScore': laneSafetyScore,
        'totalDamagePercent': totalDamagePercent,
        'crashes': crashes.map((c) => c.toJson()).toList(),
        'instructorTip': instructorTip,
      };

  factory DriveSessionResult.fromJson(Map<String, dynamic> json) {
    final rawCrashes = (json['crashes'] as List<dynamic>? ?? []);
    final parsedCrashes = <CrashRecord>[];
    for (final item in rawCrashes) {
      if (item is Map) {
        parsedCrashes.add(
          CrashRecord.fromJson(Map<String, dynamic>.from(item)),
        );
      }
    }

    return DriveSessionResult(
      id: json['id'] as String? ?? '',
      routeId: json['routeId'] as String? ?? '',
      routeTitle: json['routeTitle'] as String? ?? '',
      stageLabel: json['stageLabel'] as String? ?? '',
      completedAt:
          DateTime.tryParse(json['completedAt'] as String? ?? '') ?? DateTime.now(),
      totalScore: json['totalScore'] as int? ?? 0,
      elapsedSeconds: (json['elapsedSeconds'] as num?)?.toDouble() ?? 0,
      distanceMeters: (json['distanceMeters'] as num?)?.toDouble() ?? 0,
      engineStalls: json['engineStalls'] as int? ?? 0,
      gearShifts: json['gearShifts'] as int? ?? 0,
      gearShiftingScore: json['gearShiftingScore'] as int? ?? 80,
      clutchControlScore: json['clutchControlScore'] as int? ?? 80,
      brakingScore: json['brakingScore'] as int? ?? 80,
      laneSafetyScore: json['laneSafetyScore'] as int? ?? 80,
      totalDamagePercent: (json['totalDamagePercent'] as num?)?.toDouble() ?? 0,
      crashes: parsedCrashes,
      instructorTip: json['instructorTip'] as String? ?? '',
    );
  }
}