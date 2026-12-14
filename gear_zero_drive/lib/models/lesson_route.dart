class RoadSegment {
  final int index;
  final double curve;        // -1.0 (sharp left) to +1.0 (sharp right)
  final double slope;        // -0.5 (downhill) to +0.5 (uphill)
  final String roadName;
  final int speedLimitKmh;
  final int laneCount;
  final double? latitude;
  final double? longitude;
  final String? turnInstruction;

  const RoadSegment({
    required this.index,
    required this.curve,
    required this.slope,
    required this.roadName,
    this.speedLimitKmh = 50,
    this.laneCount = 4,
    this.latitude,
    this.longitude,
    this.turnInstruction,
  });
}

class LessonRoute {
  final String id;
  final String title;
  final String stageLabel;
  final String description;
  final String targetLabel;
  final double targetDistanceMeters;
  final int speedLimitKmh;
  final double trafficDensity; // 0.0 .. 1.0
  final bool isFreeDrive;
  final bool isHillStage;
  final bool isReverseStage;
  final List<RoadSegment> customSegments;

  const LessonRoute({
    required this.id,
    required this.title,
    required this.stageLabel,
    required this.description,
    required this.targetLabel,
    required this.targetDistanceMeters,
    required this.speedLimitKmh,
    required this.trafficDensity,
    this.isFreeDrive = false,
    this.isHillStage = false,
    this.isReverseStage = false,
    this.customSegments = const [],
  });

  static List<LessonRoute> get builtInLessons => const [
        LessonRoute(
          id: 'downtown_gridlock',
          title: 'Downtown Gridlock & Shifting',
          stageLabel: 'City Traffic • Stage 2',
          description:
              'Navigate stop-and-go city intersections using clutch bite-point launches, smooth 1st-to-3rd gear shifts, and progressive braking.',
          targetLabel: 'Target: 1.2 km • 50 km/h',
          targetDistanceMeters: 1200,
          speedLimitKmh: 50,
          trafficDensity: 0.65,
        ),
        LessonRoute(
          id: 'hill_start',
          title: 'Hill Start & Handbrake',
          stageLabel: 'Incline Control • Stage 3',
          description:
              'Hold on a 12% incline with the handbrake lever, find clutch bite, and launch cleanly without rolling backward into traffic.',
          targetLabel: 'Target: 900 m • 12% Grade',
          targetDistanceMeters: 900,
          speedLimitKmh: 45,
          trafficDensity: 0.45,
          isHillStage: true,
        ),
        LessonRoute(
          id: 'reverse_park',
          title: 'Reverse & Parallel Control',
          stageLabel: 'Precision Maneuver • Stage 4',
          description:
              'Engage Reverse (R) on the H-gate and feather the clutch to maneuver cleanly between traffic and curb markers.',
          targetLabel: 'Target: 650 m • Precision',
          targetDistanceMeters: 650,
          speedLimitKmh: 35,
          trafficDensity: 0.35,
          isReverseStage: true,
        ),
        LessonRoute(
          id: 'highway_merge',
          title: 'Highway 5th-Gear Merge',
          stageLabel: 'Expressway • Stage 5',
          description:
              'Accelerate smoothly up the ramp, shift 2nd through 5th gear, and match fast-lane highway traffic safely.',
          targetLabel: 'Target: 1.8 km • 80 km/h',
          targetDistanceMeters: 1800,
          speedLimitKmh: 80,
          trafficDensity: 0.78,
        ),
      ];
}