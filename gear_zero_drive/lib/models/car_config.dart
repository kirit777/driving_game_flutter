enum GearboxType {
  fiveSpeedManual('5-Speed + R Classic', 'Standard H-gate layout', 5, false),
  sixSpeedSport('6-Speed + R Sport', 'Close-ratio highway gate', 6, false),
  automatic('Automatic Drive', 'Auto shifting (D / R / N)', 5, true);

  final String title;
  final String subtitle;
  final int maxForwardGears;
  final bool isAuto;
  const GearboxType(this.title, this.subtitle, this.maxForwardGears, this.isAuto);
}

enum ClutchRealism {
  realistic('Realistic'),
  guided('Guided'),
  pro('Pro (No HUD)');

  final String label;
  const ClutchRealism(this.label);
}

class CarPreset {
  final String id;
  final String name;
  final String engineSpec;
  final double maxPowerFactor;
  final double brakingForce;
  final double gripFactor;
  final int colorHex;

  const CarPreset({
    required this.id,
    required this.name,
    required this.engineSpec,
    required this.maxPowerFactor,
    required this.brakingForce,
    required this.gripFactor,
    required this.colorHex,
  });

  static const List<CarPreset> presets = [
    CarPreset(
      id: 'civic_98',
      name: "Civic Trainer '98",
      engineSpec: '1.6L NATURALLY ASPIRATED',
      maxPowerFactor: 1.0,
      brakingForce: 1.0,
      gripFactor: 1.0,
      colorHex: 0xFF64748B,
    ),
    CarPreset(
      id: 'apex_gt',
      name: "Apex GT '04",
      engineSpec: '2.0L TURBO DOHC',
      maxPowerFactor: 1.32,
      brakingForce: 1.25,
      gripFactor: 1.18,
      colorHex: 0xFF2563EB,
    ),
    CarPreset(
      id: 'urban_hatch',
      name: "Metro Hatch '22",
      engineSpec: '1.2L CITY ECO',
      maxPowerFactor: 0.88,
      brakingForce: 1.12,
      gripFactor: 1.08,
      colorHex: 0xFF10B981,
    ),
  ];
}

class CarConfig {
  final String carId;
  final GearboxType gearboxType;
  final ClutchRealism clutchRealism;
  final double steeringSensitivity; // 0.30 .. 1.00
  final double clutchBiteWidth;     // 0.20 .. 0.80
  final bool rightHandDrive;

  const CarConfig({
    this.carId = 'civic_98',
    this.gearboxType = GearboxType.fiveSpeedManual,
    this.clutchRealism = ClutchRealism.realistic,
    this.steeringSensitivity = 0.72,
    this.clutchBiteWidth = 0.45,
    this.rightHandDrive = true,
  });

  CarPreset get preset => CarPreset.presets.firstWhere(
        (p) => p.id == carId,
        orElse: () => CarPreset.presets.first,
      );

  CarConfig copyWith({
    String? carId,
    GearboxType? gearboxType,
    ClutchRealism? clutchRealism,
    double? steeringSensitivity,
    double? clutchBiteWidth,
    bool? rightHandDrive,
  }) {
    return CarConfig(
      carId: carId ?? this.carId,
      gearboxType: gearboxType ?? this.gearboxType,
      clutchRealism: clutchRealism ?? this.clutchRealism,
      steeringSensitivity: steeringSensitivity ?? this.steeringSensitivity,
      clutchBiteWidth: clutchBiteWidth ?? this.clutchBiteWidth,
      rightHandDrive: rightHandDrive ?? this.rightHandDrive,
    );
  }

  Map<String, dynamic> toJson() => {
        'carId': carId,
        'gearboxIndex': gearboxType.index,
        'clutchIndex': clutchRealism.index,
        'steeringSensitivity': steeringSensitivity,
        'clutchBiteWidth': clutchBiteWidth,
        'rightHandDrive': rightHandDrive,
      };

  factory CarConfig.fromJson(Map<String, dynamic> json) {
    return CarConfig(
      carId: json['carId'] as String? ?? 'civic_98',
      gearboxType: GearboxType.values[(json['gearboxIndex'] as int? ?? 0)
          .clamp(0, GearboxType.values.length - 1)],
      clutchRealism: ClutchRealism.values[(json['clutchIndex'] as int? ?? 0)
          .clamp(0, ClutchRealism.values.length - 1)],
      steeringSensitivity: (json['steeringSensitivity'] as num?)?.toDouble() ?? 0.72,
      clutchBiteWidth: (json['clutchBiteWidth'] as num?)?.toDouble() ?? 0.45,
      rightHandDrive: json['rightHandDrive'] as bool? ?? true,
    );
  }
}