import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import '../models/car_config.dart';
import '../models/crash_record.dart';
import '../models/drive_session_result.dart';
import '../models/lesson_route.dart';
import '../services/audio_cache_service.dart';
import 'traffic_ai_manager.dart';

class CarPhysicsEngine extends ChangeNotifier {
  static const double segmentLengthMeters = 10.0;
  static const double maxSteeringWheelDeg = 540.0; // 1.5 turns each way
  static const double playerHalfWidth = 0.145;
  static const double playerHalfLengthMeters = 2.2;

  final LessonRoute route;
  final CarConfig config;
  final AudioCacheService _audio = AudioCacheService();
  final TrafficAiManager traffic = TrafficAiManager();

  // Isolated UI notifiers to eliminate 60fps full-tree rebuilds
  final ValueNotifier<int> hudTick = ValueNotifier<int>(0);
  final ValueNotifier<double> steeringNotifier = ValueNotifier<double>(0.0);
  final ValueNotifier<int> pedalTick = ValueNotifier<int>(0);
  final ValueNotifier<int> gearNotifier = ValueNotifier<int>(1);

  late final List<RoadSegment> segments;
  final List<CrashRecord> crashes = [];
  final Map<CrashSide, double> sideDamage = {
    for (final side in CrashSide.values) side: 0.0,
  };

  // Player spatial & steering state
  double playerZ = 0.0;
  double maxDistanceReached = 0.0;
  double playerX = 0.23;
  double speedKmh = 0.0;
  double steeringWheelDeg = 0.0;
  double carHeadingDeg = 0.0;
  bool isSteeringGrabbed = false;

  // Engine, gearbox & pedals
  int currentGear = 1; // -1 = R, 0 = N, 1..6 = Forward
  double rpm = 850.0;
  double clutchPedal = 0.0;
  double brakePedal = 0.0;
  double throttlePedal = 0.0;
  bool handbrakeEngaged = false;
  bool isStalled = false;

  // Signals & alerts
  bool leftSignalOn = false;
  bool rightSignalOn = false;
  double signalBlinkClock = 0.0;

  // Visual impact feedback
  double screenShake = 0.0;
  double crashFlashAlpha = 0.0;
  CrashRecord? latestCrash;
  double latestCrashBannerTimer = 0.0;
  String? transientStatusToast;
  double toastTimer = 0.0;

  // Session telemetry & scoring trackers
  double elapsedSeconds = 0.0;
  double _hudAccumulator = 0.0;
  int engineStalls = 0;
  int gearShifts = 0;
  int roughShifts = 0;
  int speedingTicks = 0;
  int wrongWayTicks = 0;
  int hardBrakeEvents = 0;
  int totalTicks = 1;
  double totalDamagePercent = 0.0;
  int _lastBarrierHitMs = 0;
  bool sessionFinished = false;
  bool isPaused = false;

  CarPhysicsEngine({
    required this.route,
    required this.config,
  }) {
    segments = _buildTrackSegments(route);
    currentGear = config.gearboxType.isAuto ? 1 : (route.isReverseStage ? 0 : 1);
    gearNotifier.value = currentGear;
    handbrakeEngaged = route.isHillStage;
    traffic.reset(
      playerZ: playerZ,
      density: route.trafficDensity,
      allSameDirection: _isHighwayRoute,
      speedLimitKmh: route.speedLimitKmh,
    );
  }

  bool get _isHighwayRoute => route.id == 'highway_merge';

  double get normalizedSteering =>
      (steeringWheelDeg / maxSteeringWheelDeg).clamp(-1.0, 1.0);

  RoadSegment get currentSegment {
    if (segments.isEmpty) {
      return const RoadSegment(
        index: 0,
        curve: 0,
        slope: 0,
        roadName: 'City Avenue',
      );
    }
    final rawIndex = (playerZ / segmentLengthMeters).floor();
    final idx =
        ((rawIndex % segments.length) + segments.length) % segments.length;
    return segments[idx];
  }

  RoadSegment segmentAtOffset(int offsetSegments) {
    final baseIndex = (playerZ / segmentLengthMeters).floor() + offsetSegments;
    final idx =
        ((baseIndex % segments.length) + segments.length) % segments.length;
    return segments[idx];
  }

  int get currentLaneNumber => TrafficAiManager.laneNumberFromX(playerX);

  bool get isRearClear => traffic.isRearClear(playerZ, playerX);

  bool get isInBiteZone {
    if (config.gearboxType.isAuto) return true;
    final halfW = config.clutchBiteWidth * 0.5;
    return clutchPedal >= (0.50 - halfW) && clutchPedal <= (0.50 + halfW);
  }

  String get clutchStatusText {
    if (isStalled) return 'Engine Stalled';
    if (config.gearboxType.isAuto) return 'Auto Ready';
    if (clutchPedal > 0.72) return 'Clutch Disengaged';
    if (isInBiteZone) return 'Bite Point';
    return 'Clutch Ready';
  }

  String get gearDisplayLabel {
    if (currentGear == -1) return 'R';
    if (currentGear == 0) return 'N';
    if (config.gearboxType.isAuto) return 'D$currentGear';
    return '$currentGear';
  }

  LatLng? get currentLatLng {
    final seg = currentSegment;
    if (seg.latitude == null || seg.longitude == null) return null;
    return LatLng(seg.latitude!, seg.longitude!);
  }

  void _bumpHud() {
    hudTick.value++;
  }

  // --- Player Inputs ---

  void setSteeringAngle(double degrees, {required bool grabbed}) {
    final clamped = degrees.clamp(-maxSteeringWheelDeg, maxSteeringWheelDeg);
    steeringWheelDeg = clamped;
    isSteeringGrabbed = grabbed;
    if ((steeringNotifier.value - clamped).abs() > 0.25) {
      steeringNotifier.value = clamped;
    }
  }

  void setClutch(double value) {
    final next = value.clamp(0.0, 1.0);
    if ((clutchPedal - next).abs() < 0.01 && next != 0.0) return;
    clutchPedal = next;
    pedalTick.value++;
  }

  void setBrake(double value) {
    final prev = brakePedal;
    final next = value.clamp(0.0, 1.0);
    if ((brakePedal - next).abs() < 0.01 && next != 0.0) return;
    brakePedal = next;
    if (brakePedal > 0.78 && prev <= 0.78 && speedKmh.abs() > 38.0) {
      hardBrakeEvents++;
      _audio.playSfx(GameSound.brakeScreech, volume: 0.55);
    }
    pedalTick.value++;
  }

  void setThrottle(double value) {
    final next = value.clamp(0.0, 1.0);
    if ((throttlePedal - next).abs() < 0.01 && next != 0.0) return;
    throttlePedal = next;
    if (isStalled && throttlePedal > 0.2 && config.gearboxType.isAuto) {
      restartEngine();
    }
    pedalTick.value++;
  }

  void toggleHandbrake() {
    handbrakeEngaged = !handbrakeEngaged;
    _audio.playSfx(GameSound.uiClick, volume: 0.6);
    _showToast(handbrakeEngaged ? 'Handbrake Engaged' : 'Handbrake Released');
    _bumpHud();
  }

  void toggleLeftSignal() {
    leftSignalOn = !leftSignalOn;
    if (leftSignalOn) rightSignalOn = false;
    _audio.playSfx(GameSound.uiClick, volume: 0.4);
    _bumpHud();
  }

  void toggleRightSignal() {
    rightSignalOn = !rightSignalOn;
    if (rightSignalOn) leftSignalOn = false;
    _audio.playSfx(GameSound.uiClick, volume: 0.4);
    _bumpHud();
  }

  void honkHorn() {
    _audio.playSfx(GameSound.carHorn, volume: 0.85);
  }

  void restartEngine() {
    isStalled = false;
    rpm = 900.0;
    _audio.playSfx(GameSound.gearShift, volume: 0.65);
    _showToast('Engine Restarted');
    _bumpHud();
  }

  void shiftGear(int targetGear) {
    final maxG = config.gearboxType.maxForwardGears;
    final clamped = targetGear.clamp(-1, maxG);
    if (clamped == currentGear) return;

    if (clamped == -1 && speedKmh > 10.0) {
      roughShifts++;
      _audio.playSfx(GameSound.engineStall, volume: 0.5);
      _showToast('Slow down before engaging Reverse');
      _bumpHud();
      return;
    }

    if (!config.gearboxType.isAuto &&
        clamped != 0 &&
        config.clutchRealism != ClutchRealism.guided &&
        clutchPedal < 0.40) {
      roughShifts++;
      _showToast('Press Clutch to shift smoothly');
    }

    currentGear = clamped;
    gearShifts++;
    gearNotifier.value = currentGear;
    _audio.playSfx(GameSound.gearShift, volume: 0.75);
    _bumpHud();
  }

  void setPaused(bool paused) {
    isPaused = paused;
    _bumpHud();
  }

  // --- Main 60 FPS Simulation Step ---

  void step(double rawDt) {
    if (isPaused || sessionFinished) return;
    final dt = rawDt.clamp(0.001, 0.05);

    elapsedSeconds += dt;
    signalBlinkClock += dt;
    totalTicks++;

    bool urgentHudUpdate = false;

    if (screenShake > 0) screenShake = max(0.0, screenShake - dt * 16.0);
    if (crashFlashAlpha > 0) {
      crashFlashAlpha = max(0.0, crashFlashAlpha - dt * 2.2);
    }
    if (latestCrashBannerTimer > 0) {
      latestCrashBannerTimer = max(0.0, latestCrashBannerTimer - dt);
      if (latestCrashBannerTimer <= 0) urgentHudUpdate = true;
    }
    if (toastTimer > 0) {
      toastTimer = max(0.0, toastTimer - dt);
      if (toastTimer <= 0) {
        transientStatusToast = null;
        urgentHudUpdate = true;
      }
    }

    final seg = currentSegment;

    // 1. Automatic gearbox shifting if enabled
    if (config.gearboxType.isAuto && currentGear >= 1) {
      if (rpm > 5200 && currentGear < config.gearboxType.maxForwardGears) {
        currentGear++;
        gearShifts++;
        gearNotifier.value = currentGear;
        urgentHudUpdate = true;
        _audio.playSfx(GameSound.gearShift, volume: 0.4);
      } else if (rpm < 1550 &&
          currentGear > 1 &&
          speedKmh < _gearMaxSpeed(currentGear - 1) * 0.78) {
        currentGear--;
        gearShifts++;
        gearNotifier.value = currentGear;
        urgentHudUpdate = true;
      }
    }

    // 2. Longitudinal Engine, Clutch, Brake & Slope Physics
    final double effectiveClutchEngagement;
    if (config.gearboxType.isAuto) {
      effectiveClutchEngagement = currentGear == 0 ? 0.0 : 1.0;
    } else if (currentGear == 0) {
      effectiveClutchEngagement = 0.0;
    } else {
      effectiveClutchEngagement = (1.0 - clutchPedal).clamp(0.0, 1.0);
    }

    final gearRatio = _gearTorqueMultiplier(currentGear);
    final maxGearSpd = _gearMaxSpeed(currentGear);
    final power = config.preset.maxPowerFactor;

    double accelKmhPerSec = 0.0;

    if (!isStalled && currentGear != 0) {
      final creep = (currentGear == 1 || currentGear == -1) ? 0.14 : 0.0;
      final driveInput = max(throttlePedal, creep);
      final direction = currentGear == -1 ? -1.0 : 1.0;

      final speedRatio = (speedKmh.abs() / maxGearSpd).clamp(0.0, 1.35);
      final torqueFalloff = (1.18 - speedRatio * 0.85).clamp(0.0, 1.15);

      accelKmhPerSec += direction *
          driveInput *
          effectiveClutchEngagement *
          gearRatio *
          torqueFalloff *
          power *
          26.0;

      if (throttlePedal < 0.05 && effectiveClutchEngagement > 0.4) {
        accelKmhPerSec -= speedKmh.sign * (4.5 * gearRatio * 0.35);
      }
    }

    // Hill gravity effect
    accelKmhPerSec += -seg.slope * 22.0;

    // Aerodynamic drag + rolling resistance
    final drag = speedKmh * 0.08 + speedKmh * speedKmh.abs() * 0.0011;
    accelKmhPerSec -= drag;

    // Service brakes & handbrake
    final brakePower = (brakePedal * 68.0 * config.preset.brakingForce) +
        (handbrakeEngaged ? 52.0 : 0.0);
    if (brakePower > 0.1) {
      if (speedKmh.abs() < brakePower * dt + 0.6) {
        speedKmh = 0.0;
        accelKmhPerSec = 0.0;
      } else {
        accelKmhPerSec -= speedKmh.sign * brakePower;
      }
    }

    speedKmh = (speedKmh + accelKmhPerSec * dt).clamp(-38.0, 155.0);
    if (speedKmh.abs() < 0.15 && throttlePedal < 0.05 && seg.slope.abs() < 0.05) {
      speedKmh = 0.0;
    }

    // 3. RPM & Manual Stall Simulation
    if (isStalled) {
      rpm = max(0.0, rpm - 2600 * dt);
    } else if (currentGear == 0 || effectiveClutchEngagement < 0.15) {
      final freeTarget = 850.0 + throttlePedal * 5400.0;
      rpm += (freeTarget - rpm) * min(1.0, dt * 7.5);
    } else {
      final wheelRpm = 850.0 + (speedKmh.abs() / maxGearSpd) * 5350.0;
      final slipBoost =
          (1.0 - effectiveClutchEngagement) * throttlePedal * 2400.0;
      final targetRpm = (wheelRpm + slipBoost).clamp(500.0, 6900.0);
      rpm += (targetRpm - rpm) * min(1.0, dt * 8.5);

      final canStall = !config.gearboxType.isAuto &&
          config.clutchRealism != ClutchRealism.guided;
      if (canStall &&
          effectiveClutchEngagement > 0.82 &&
          throttlePedal < 0.08 &&
          speedKmh.abs() < (currentGear >= 2 ? 10.0 : 2.5) &&
          (brakePedal > 0.35 || handbrakeEngaged || currentGear >= 2)) {
        isStalled = true;
        engineStalls++;
        urgentHudUpdate = true;
        _audio.playSfx(GameSound.engineStall, volume: 0.85);
        _showToast('Engine Stalled! Tap Start Engine');
      }
    }

    _audio.updateEngineRpm(rpm, isStalled);

    // 4. Steering Wheel -> Car Turning Kinematics & Self-Centering
    if (!isSteeringGrabbed && speedKmh.abs() > 2.5 && steeringWheelDeg != 0.0) {
      final selfCenterRate = (240.0 + speedKmh.abs() * 5.0) * dt;
      if (steeringWheelDeg.abs() <= selfCenterRate) {
        steeringWheelDeg = 0.0;
      } else {
        steeringWheelDeg -= steeringWheelDeg.sign * selfCenterRate;
      }
      if ((steeringNotifier.value - steeringWheelDeg).abs() > 0.4) {
        steeringNotifier.value = steeringWheelDeg;
      }
    }

    final speedFactor = (speedKmh.abs() / 38.0).clamp(0.0, 1.35);
    final reverseSign = speedKmh < -0.5 ? -1.0 : 1.0;
    final steerTurnRate = normalizedSteering *
        (0.85 + config.steeringSensitivity * 0.95) *
        config.preset.gripFactor *
        speedFactor *
        reverseSign;

    final curvePush =
        -seg.curve * (speedKmh / 65.0) * (speedKmh.abs() / 55.0) * 0.55;
    playerX += (steerTurnRate + curvePush) * dt;

    final targetHeading =
        normalizedSteering * 18.0 * (0.35 + speedFactor * 0.65);
    carHeadingDeg += (targetHeading - carHeadingDeg) * min(1.0, dt * 10.0);

    playerZ += (speedKmh / 3.6) * dt;
    if (playerZ < -25.0) playerZ = -25.0;
    if (playerZ > maxDistanceReached) maxDistanceReached = playerZ;

    if (speedKmh > seg.speedLimitKmh + 8) speedingTicks++;
    if (!_isHighwayRoute && playerX < -0.05 && speedKmh > 12) wrongWayTicks++;

    // 5. Update AI Traffic
    traffic.update(
      dt: dt,
      playerZ: playerZ,
      playerSpeedKmh: speedKmh,
      density: route.trafficDensity,
      allSameDirection: _isHighwayRoute,
      speedLimitKmh: seg.speedLimitKmh,
    );

    // 6. Collisions
    final crashCountBefore = crashes.length;
    _checkBarrierCollisions(seg);
    _checkTrafficCollisions(seg);
    if (crashes.length != crashCountBefore) urgentHudUpdate = true;

    // 7. Completion Check
    if (totalDamagePercent >= 100.0) {
      sessionFinished = true;
      urgentHudUpdate = true;
      _showToast('Vehicle Disabled — Evaluation Ready');
    } else if (!route.isFreeDrive &&
        maxDistanceReached >= route.targetDistanceMeters) {
      sessionFinished = true;
      urgentHudUpdate = true;
    }

    // Repaint ONLY the 3D road canvas & analog gauge needles at 60 FPS
    notifyListeners();

    // Update HUD text, damage icon & minimap at ~12 FPS (or immediately on events)
    _hudAccumulator += dt;
    if (urgentHudUpdate || _hudAccumulator >= 0.085) {
      _hudAccumulator = 0.0;
      _bumpHud();
    }
  }

  void _checkBarrierCollisions(RoadSegment seg) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    const double roadEdgeLimit = 0.89;

    if (playerX < -roadEdgeLimit || playerX > roadEdgeLimit) {
      final hitLeft = playerX < -roadEdgeLimit;
      playerX = playerX.clamp(-roadEdgeLimit, roadEdgeLimit);

      if (speedKmh.abs() > 4.0 && nowMs - _lastBarrierHitMs > 750) {
        _lastBarrierHitMs = nowMs;

        final CrashSide side;
        if (hitLeft) {
          side = carHeadingDeg < -5
              ? CrashSide.frontLeft
              : (carHeadingDeg > 5 ? CrashSide.rearLeft : CrashSide.left);
        } else {
          side = carHeadingDeg > 5
              ? CrashSide.frontRight
              : (carHeadingDeg < -5 ? CrashSide.rearRight : CrashSide.right);
        }

        final impactSpeed = max(8.0, speedKmh.abs() * 0.45);
        _registerCrash(
          side: side,
          objectType: hitLeft
              ? CrashObjectType.leftBarrier
              : CrashObjectType.rightBarrier,
          seg: seg,
          impactSpeedKmh: impactSpeed,
          damageAmount: (impactSpeed * 0.24).clamp(4.0, 22.0),
        );

        playerX += hitLeft ? 0.05 : -0.05;
        speedKmh *= 0.68;
      }
    }
  }

  void _checkTrafficCollisions(RoadSegment seg) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    for (final car in traffic.cars) {
      if (nowMs - car.lastHitTimeMs < 900) continue;

      final dz = car.z - playerZ;
      final dx = car.lateralX - playerX;

      final combinedHalfLen =
          playerHalfLengthMeters + car.type.lengthMeters * 0.5;
      final combinedHalfWidth = playerHalfWidth + car.type.widthRatio;

      if (dz.abs() < combinedHalfLen && dx.abs() < combinedHalfWidth) {
        car.lastHitTimeMs = nowMs;

        final normZ = dz / combinedHalfLen;
        final normX = dx / combinedHalfWidth;
        final CrashSide side = _resolveCrashSide(normX: normX, normZ: normZ);

        final relSpeed = (speedKmh - car.speedKmh).abs().clamp(10.0, 140.0);
        final damage = (relSpeed * 0.36).clamp(8.0, 38.0);

        _registerCrash(
          side: side,
          objectType: car.isOncoming
              ? CrashObjectType.oncomingTraffic
              : CrashObjectType.sameDirTraffic,
          seg: seg,
          impactSpeedKmh: relSpeed,
          damageAmount: damage,
        );

        if (dz > 0) {
          speedKmh = min(speedKmh * 0.30, car.speedKmh * 0.5);
          playerZ -= 0.9;
        } else {
          speedKmh = max(speedKmh * 0.55, 8.0);
          playerZ += 0.7;
        }
        playerX = (playerX - dx.sign * 0.09).clamp(-0.85, 0.85);
      }
    }
  }

  CrashSide _resolveCrashSide({required double normX, required double normZ}) {
    if (normZ > 0.38) {
      if (normX < -0.32) return CrashSide.frontLeft;
      if (normX > 0.32) return CrashSide.frontRight;
      return CrashSide.front;
    } else if (normZ < -0.38) {
      if (normX < -0.32) return CrashSide.rearLeft;
      if (normX > 0.32) return CrashSide.rearRight;
      return CrashSide.rear;
    } else {
      return normX < 0 ? CrashSide.left : CrashSide.right;
    }
  }

  void _registerCrash({
    required CrashSide side,
    required CrashObjectType objectType,
    required RoadSegment seg,
    required double impactSpeedKmh,
    required double damageAmount,
  }) {
    final record = CrashRecord(
      id: 'crash_${crashes.length + 1}_${DateTime.now().millisecondsSinceEpoch}',
      timestamp: DateTime.now(),
      side: side,
      objectType: objectType,
      roadName: seg.roadName,
      distanceMeters: max(0.0, playerZ),
      laneNumber: currentLaneNumber,
      impactSpeedKmh: impactSpeedKmh,
      damageAmount: damageAmount,
      latitude: seg.latitude,
      longitude: seg.longitude,
    );

    crashes.insert(0, record);
    sideDamage[side] =
        ((sideDamage[side] ?? 0.0) + damageAmount / 45.0).clamp(0.0, 1.0);
    totalDamagePercent = (totalDamagePercent + damageAmount).clamp(0.0, 100.0);

    latestCrash = record;
    latestCrashBannerTimer = 3.8;
    screenShake = (impactSpeedKmh / 14.0).clamp(3.0, 11.0);
    crashFlashAlpha = 0.75;

    _audio.playSfx(GameSound.crashImpact, volume: 0.95);
  }

  DriveSessionResult buildResult() {
    final gearScore = (100 - roughShifts * 7 - engineStalls * 6).clamp(35, 100);
    final clutchScore =
        (100 - engineStalls * 12 - roughShifts * 4).clamp(30, 100);
    final brakingScore = (100 - hardBrakeEvents * 8).clamp(40, 100);

    final speedPenalty = ((speedingTicks / totalTicks) * 45).round();
    final wrongWayPenalty = ((wrongWayTicks / totalTicks) * 55).round();
    final crashPenalty = crashes.length * 14;
    final laneSafetyScore =
        (100 - speedPenalty - wrongWayPenalty - crashPenalty).clamp(15, 100);

    final totalScore = ((gearScore * 0.25) +
            (clutchScore * 0.22) +
            (brakingScore * 0.18) +
            (laneSafetyScore * 0.35))
        .round()
        .clamp(0, 100);

    String tip;
    if (crashes.isNotEmpty) {
      final first = crashes.first;
      tip =
          'Watch your ${first.side.label.toLowerCase()} clearance near ${first.roadName}. Anticipate traffic spacing and ease off the gas earlier.';
    } else if (engineStalls > 0) {
      tip =
          'Hold the clutch near the bite zone while applying light throttle (1,800 RPM) to eliminate stalls during launches.';
    } else if (speedPenalty > 10) {
      tip =
          'Keep an eye on the posted speed limit sign in the top-right HUD and shift up smoothly to maintain steady cruising RPM.';
    } else {
      tip =
          'Smooth shifting and clean lane discipline! Try shifting to 4th/5th gear at 55–75 km/h on Highway Merge for optimal torque.';
    }

    return DriveSessionResult(
      id: 'res_${DateTime.now().millisecondsSinceEpoch}',
      routeId: route.id,
      routeTitle: route.title,
      stageLabel: route.stageLabel,
      completedAt: DateTime.now(),
      totalScore: totalScore,
      elapsedSeconds: elapsedSeconds,
      distanceMeters: maxDistanceReached,
      engineStalls: engineStalls,
      gearShifts: gearShifts,
      gearShiftingScore: gearScore,
      clutchControlScore: clutchScore,
      brakingScore: brakingScore,
      laneSafetyScore: laneSafetyScore,
      totalDamagePercent: totalDamagePercent,
      crashes: List.unmodifiable(crashes),
      instructorTip: tip,
    );
  }

  void _showToast(String msg) {
    transientStatusToast = msg;
    toastTimer = 2.6;
  }

  double _gearTorqueMultiplier(int gear) {
    return switch (gear) {
      -1 => 2.1,
      1 => 2.6,
      2 => 1.85,
      3 => 1.38,
      4 => 1.05,
      5 => 0.85,
      6 => 0.72,
      _ => 0.0,
    };
  }

  double _gearMaxSpeed(int gear) {
    return switch (gear) {
      -1 => 34.0,
      1 => 36.0,
      2 => 62.0,
      3 => 92.0,
      4 => 122.0,
      5 => 146.0,
      6 => 165.0,
      _ => 40.0,
    };
  }

  List<RoadSegment> _buildTrackSegments(LessonRoute r) {
    if (r.customSegments.isNotEmpty) {
      return r.customSegments;
    }

    final List<RoadSegment> list = [];
    final int count = (r.targetDistanceMeters / segmentLengthMeters).ceil() + 40;
    final roadNames = switch (r.id) {
      'hill_start' => ['Ridgecrest Incline', 'Summit Grade Rd', 'Hilltop Terrace'],
      'reverse_park' => ['Civic Plaza Loop', 'Harbor Dock Lane', 'Market Square'],
      'highway_merge' => ['Metro Expressway I-9', 'Coastal Bypass', 'Skyline Tollway'],
      _ => ['Downtown Avenue', 'Central Boulevard', 'Midtown Crossing'],
    };

    for (int i = 0; i < count; i++) {
      double curve = 0.0;
      double slope = 0.0;
      String? instruction = 'Proceed Straight • ${r.targetDistanceMeters.round()}m';

      if (r.id == 'downtown_gridlock') {
        if (i >= 20 && i < 42) {
          curve = 0.42;
          instruction = 'Gentle Curve Right • 120m';
        } else if (i >= 55 && i < 78) {
          curve = -0.48;
          instruction = 'Curve Left Ahead • 150m';
        } else if (i >= 95 && i < 115) {
          curve = 0.35;
          instruction = 'Stay in Lane • City Center';
        }
      } else if (r.id == 'hill_start') {
        slope = (i >= 5 && i < 45)
            ? 0.34
            : (i >= 55 && i < 85 ? -0.18 : 0.14);
        curve = sin(i * 0.07) * 0.32;
        instruction = slope > 0.2
            ? '12% Uphill Grade • Hold Bite Point'
            : 'Steady Crest Ahead';
      } else if (r.id == 'reverse_park') {
        curve = sin(i * 0.06) * 0.25;
        instruction = 'Practice Smooth Reverse & Curb Clearance';
      } else if (r.id == 'highway_merge') {
        curve = sin(i * 0.045) * 0.58;
        slope = cos(i * 0.03) * 0.12;
        instruction = curve > 0.25
            ? 'Sweep Right • Merge 5th Gear'
            : (curve < -0.25
                ? 'Sweep Left • Match Fast Lane'
                : 'Expressway Clear • Shift Up');
      }

      list.add(
        RoadSegment(
          index: i,
          curve: curve,
          slope: slope,
          roadName: roadNames[(i ~/ 38) % roadNames.length],
          speedLimitKmh: r.speedLimitKmh,
          laneCount: 4,
          turnInstruction: instruction,
        ),
      );
    }
    return list;
  }

  @override
  void dispose() {
    hudTick.dispose();
    steeringNotifier.dispose();
    pedalTick.dispose();
    gearNotifier.dispose();
    super.dispose();
  }
}