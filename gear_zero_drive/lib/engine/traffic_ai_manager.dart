import 'dart:math';
import 'package:flutter/material.dart';

enum TrafficVehicleType {
  sedan(widthRatio: 0.15, lengthMeters: 4.5, heightRatio: 0.58),
  suv(widthRatio: 0.165, lengthMeters: 4.9, heightRatio: 0.72),
  taxi(widthRatio: 0.15, lengthMeters: 4.5, heightRatio: 0.60),
  truck(widthRatio: 0.185, lengthMeters: 7.4, heightRatio: 1.05),
  sports(widthRatio: 0.155, lengthMeters: 4.3, heightRatio: 0.48);

  final double widthRatio;
  final double lengthMeters;
  final double heightRatio;
  const TrafficVehicleType({
    required this.widthRatio,
    required this.lengthMeters,
    required this.heightRatio,
  });
}

class TrafficCar {
  final String id;
  final TrafficVehicleType type;
  final Color bodyColor;
  final bool isOncoming;

  int laneIndex; // 0..3 (left to right)
  double z; // Longitudinal meters along road
  double lateralX; // -1.0 (left curb) .. +1.0 (right curb)
  double targetLateralX;
  double speedKmh; // Positive = forward, Negative = oncoming
  double preferredSpeedKmh;
  bool isBraking;
  int turnSignal; // -1 left, 0 none, +1 right
  int lastHitTimeMs;

  TrafficCar({
    required this.id,
    required this.type,
    required this.bodyColor,
    required this.isOncoming,
    required this.laneIndex,
    required this.z,
    required this.lateralX,
    required this.speedKmh,
    required this.preferredSpeedKmh,
    this.isBraking = false,
    this.turnSignal = 0,
    this.lastHitTimeMs = 0,
  }) : targetLateralX = lateralX;
}

class TrafficAiManager {
  /// Normalized center positions of the 4 road lanes
  static const List<double> laneCenters = [-0.68, -0.23, 0.23, 0.68];

  static const List<Color> _carColors = [
    Color(0xFFDC2626), // Crimson
    Color(0xFF2563EB), // Cobalt
    Color(0xFFE2E8F0), // Pearl Silver
    Color(0xFF1E293B), // Graphite
    Color(0xFF059669), // Emerald
    Color(0xFFF59E0B), // Taxi Amber
    Color(0xFF7C3AED), // Deep Violet
    Color(0xFF0284C7), // Sky Metallic
  ];

  final Random _rng = Random();
  final List<TrafficCar> cars = [];

  int _idCounter = 0;
  double _spawnAccumulator = 0.0;
  double _laneChangeTimer = 0.0;

  static int laneNumberFromX(double x) {
    if (x < -0.45) return 1;
    if (x < 0.0) return 2;
    if (x < 0.45) return 3;
    return 4;
  }

  void reset({
    required double playerZ,
    required double density,
    required bool allSameDirection,
    required int speedLimitKmh,
  }) {
    cars.clear();
    _idCounter = 0;
    _spawnAccumulator = 0.0;
    _laneChangeTimer = 0.0;

    final initialCount = (5 + (density * 8)).round().clamp(3, 13);
    for (int i = 0; i < initialCount; i++) {
      final z = playerZ + 28.0 + i * (26.0 + _rng.nextDouble() * 14.0);
      _spawnCarAt(
        z: z,
        allSameDirection: allSameDirection,
        speedLimitKmh: speedLimitKmh,
      );
    }
  }

  void update({
    required double dt,
    required double playerZ,
    required double playerSpeedKmh,
    required double density,
    required bool allSameDirection,
    required int speedLimitKmh,
  }) {
    // Move all cars and evaluate safe following distances
    for (final car in cars) {
      car.isBraking = false;

      // Check car immediately ahead in same lane & direction
      double targetSpeed = car.preferredSpeedKmh;
      for (final other in cars) {
        if (other.id == car.id) continue;
        if ((other.lateralX - car.lateralX).abs() > 0.28) continue;
        if (other.isOncoming != car.isOncoming) continue;

        final dz = car.isOncoming ? (car.z - other.z) : (other.z - car.z);
        if (dz > 0 && dz < 22.0) {
          final otherAbs = other.speedKmh.abs();
          if (dz < 11.0) {
            targetSpeed = (otherAbs * 0.75).clamp(10.0, 110.0);
            car.isBraking = true;
          } else if (otherAbs < targetSpeed.abs()) {
            targetSpeed = otherAbs;
            car.isBraking = true;
          }
        }
      }

      // Smoothly adapt speed
      final desiredSigned = car.isOncoming ? -targetSpeed.abs() : targetSpeed.abs();
      final accelRate = car.isBraking ? 42.0 : 18.0;
      if (car.speedKmh < desiredSigned) {
        car.speedKmh = min(desiredSigned, car.speedKmh + accelRate * dt);
      } else if (car.speedKmh > desiredSigned) {
        car.speedKmh = max(desiredSigned, car.speedKmh - accelRate * dt);
      }

      // Advance longitudinal position (km/h -> m/s)
      car.z += (car.speedKmh / 3.6) * dt;

      // Smooth lane change interpolation
      if ((car.targetLateralX - car.lateralX).abs() > 0.005) {
        final dir = (car.targetLateralX - car.lateralX).sign;
        car.turnSignal = dir > 0 ? 1 : -1;
        car.lateralX += dir * 0.34 * dt;
        if ((car.targetLateralX - car.lateralX).abs() <= 0.015) {
          car.lateralX = car.targetLateralX;
          car.turnSignal = 0;
        }
      } else {
        car.turnSignal = 0;
      }
    }

    // Periodic realistic lane changes for same-direction cars
    _laneChangeTimer += dt;
    if (_laneChangeTimer > 3.2) {
      _laneChangeTimer = 0.0;
      _tryRandomLaneChange(allSameDirection: allSameDirection, playerZ: playerZ);
    }

    // Remove cars far behind or too far ahead
    cars.removeWhere((c) => c.z < playerZ - 42.0 || c.z > playerZ + 290.0);

    // Spawn new traffic ahead based on density
    final targetCarCount = (5 + (density * 10)).round().clamp(4, 16);
    _spawnAccumulator += dt;
    if (cars.length < targetCarCount && _spawnAccumulator >= 0.45) {
      _spawnAccumulator = 0.0;
      final spawnZ = playerZ + 175.0 + _rng.nextDouble() * 95.0;
      _spawnCarAt(
        z: spawnZ,
        allSameDirection: allSameDirection,
        speedLimitKmh: speedLimitKmh,
      );
    }
  }

  bool isRearClear(double playerZ, double playerX) {
    for (final car in cars) {
      final dz = playerZ - car.z;
      if (dz > 2.5 && dz < 26.0 && (car.lateralX - playerX).abs() < 0.45) {
        return false;
      }
    }
    return true;
  }

  void _spawnCarAt({
    required double z,
    required bool allSameDirection,
    required int speedLimitKmh,
  }) {
    final laneIndex = _rng.nextInt(4);
    final lateral = laneCenters[laneIndex];

    // Prevent spawning on top of another vehicle
    for (final existing in cars) {
      if ((existing.z - z).abs() < 20.0 &&
          (existing.lateralX - lateral).abs() < 0.32) {
        return;
      }
    }

    final isOncoming = !allSameDirection && laneIndex <= 1;
    final roll = _rng.nextDouble();
    final TrafficVehicleType type;
    if (roll < 0.36) {
      type = TrafficVehicleType.sedan;
    } else if (roll < 0.58) {
      type = TrafficVehicleType.suv;
    } else if (roll < 0.74) {
      type = TrafficVehicleType.taxi;
    } else if (roll < 0.88) {
      type = TrafficVehicleType.sports;
    } else {
      type = TrafficVehicleType.truck;
    }

    final color = type == TrafficVehicleType.taxi
        ? const Color(0xFFF59E0B)
        : _carColors[_rng.nextInt(_carColors.length)];

    double baseSpeed = speedLimitKmh * (0.55 + _rng.nextDouble() * 0.42);
    if (type == TrafficVehicleType.truck) baseSpeed *= 0.78;
    if (type == TrafficVehicleType.sports) baseSpeed *= 1.12;
    if (laneIndex == 2 || laneIndex == 1) baseSpeed *= 1.08;
    baseSpeed = baseSpeed.clamp(22.0, 98.0);

    final signedSpeed = isOncoming ? -baseSpeed : baseSpeed;

    cars.add(
      TrafficCar(
        id: 'ai_${_idCounter++}',
        type: type,
        bodyColor: color,
        isOncoming: isOncoming,
        laneIndex: laneIndex,
        z: z,
        lateralX: lateral,
        speedKmh: signedSpeed,
        preferredSpeedKmh: baseSpeed,
      ),
    );
  }

  void _tryRandomLaneChange({
    required bool allSameDirection,
    required double playerZ,
  }) {
    final candidates = cars.where((c) {
      return !c.isOncoming &&
          c.z > playerZ + 28.0 &&
          c.z < playerZ + 140.0 &&
          c.turnSignal == 0;
    }).toList();

    if (candidates.isEmpty) return;
    final chosen = candidates[_rng.nextInt(candidates.length)];

    final minLane = allSameDirection ? 0 : 2;
    final maxLane = 3;
    final options = <int>[];
    if (chosen.laneIndex - 1 >= minLane) options.add(chosen.laneIndex - 1);
    if (chosen.laneIndex + 1 <= maxLane) options.add(chosen.laneIndex + 1);
    if (options.isEmpty) return;

    final nextLane = options[_rng.nextInt(options.length)];
    final nextX = laneCenters[nextLane];

    // Check clearance in target lane
    final blocked = cars.any((other) =>
        other.id != chosen.id &&
        (other.lateralX - nextX).abs() < 0.30 &&
        (other.z - chosen.z).abs() < 18.0);
    if (blocked) return;

    chosen.laneIndex = nextLane;
    chosen.targetLateralX = nextX;
  }
}