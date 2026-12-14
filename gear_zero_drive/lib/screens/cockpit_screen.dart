import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import '../core/theme/app_theme.dart';
import '../engine/car_physics_engine.dart';
import '../engine/road_3d_painter.dart';
import '../models/car_config.dart';
import '../models/lesson_route.dart';
import '../services/audio_cache_service.dart';
import '../widgets/analog_cluster_widget.dart';
import '../widgets/damage_hud_widget.dart';
import '../widgets/h_gate_shifter_widget.dart';
import '../widgets/live_minimap_widget.dart';
import '../widgets/pedals_panel_widget.dart';
import '../widgets/steering_wheel_widget.dart';

class CockpitScreen extends StatefulWidget {
  final LessonRoute route;
  final CarConfig carConfig;
  final List<LatLng> mapPolyline;

  const CockpitScreen({
    super.key,
    required this.route,
    required this.carConfig,
    this.mapPolyline = const [],
  });

  @override
  State<CockpitScreen> createState() => _CockpitScreenState();
}

class _CockpitScreenState extends State<CockpitScreen>
    with SingleTickerProviderStateMixin {
  late final CarPhysicsEngine _engine;
  late final Ticker _ticker;
  final AudioCacheService _audio = AudioCacheService();
  final FocusNode _focusNode = FocusNode();

  final Set<LogicalKeyboardKey> _heldKeys = {};
  Duration _lastTick = Duration.zero;
  bool _hasPoppedResult = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    _engine = CarPhysicsEngine(
      route: widget.route,
      config: widget.carConfig,
    );
    _audio.startEngineLoop();
    _ticker = createTicker(_onTick)..start();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  void _onTick(Duration elapsed) {
    if (_lastTick == Duration.zero) {
      _lastTick = elapsed;
      return;
    }
    final dt = (elapsed - _lastTick).inMicroseconds / 1000000.0;
    _lastTick = elapsed;

    _applyKeyboardControls(dt);
    _engine.step(dt);

    if (_engine.sessionFinished && !_hasPoppedResult) {
      _finishSession();
    }
  }

  void _applyKeyboardControls(double dt) {
    if (_heldKeys.isEmpty) return;

    final left = _heldKeys.contains(LogicalKeyboardKey.keyA) ||
        _heldKeys.contains(LogicalKeyboardKey.arrowLeft);
    final right = _heldKeys.contains(LogicalKeyboardKey.keyD) ||
        _heldKeys.contains(LogicalKeyboardKey.arrowRight);

    if (left && !right) {
      _engine.setSteeringAngle(_engine.steeringWheelDeg - 420 * dt,
          grabbed: true);
    } else if (right && !left) {
      _engine.setSteeringAngle(_engine.steeringWheelDeg + 420 * dt,
          grabbed: true);
    }
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    if (event is KeyDownEvent) {
      _heldKeys.add(key);

      if (key == LogicalKeyboardKey.keyW || key == LogicalKeyboardKey.arrowUp) {
        _engine.setThrottle(1.0);
      } else if (key == LogicalKeyboardKey.keyS ||
          key == LogicalKeyboardKey.arrowDown) {
        _engine.setBrake(1.0);
      } else if (key == LogicalKeyboardKey.shiftLeft ||
          key == LogicalKeyboardKey.shiftRight) {
        _engine.setClutch(1.0);
      } else if (key == LogicalKeyboardKey.space) {
        _engine.toggleHandbrake();
      } else if (key == LogicalKeyboardKey.keyH) {
        _engine.honkHorn();
      } else if (key == LogicalKeyboardKey.digit1) {
        _engine.shiftGear(1);
      } else if (key == LogicalKeyboardKey.digit2) {
        _engine.shiftGear(2);
      } else if (key == LogicalKeyboardKey.digit3) {
        _engine.shiftGear(3);
      } else if (key == LogicalKeyboardKey.digit4) {
        _engine.shiftGear(4);
      } else if (key == LogicalKeyboardKey.digit5) {
        _engine.shiftGear(5);
      } else if (key == LogicalKeyboardKey.digit6) {
        _engine.shiftGear(6);
      } else if (key == LogicalKeyboardKey.keyR) {
        _engine.shiftGear(-1);
      } else if (key == LogicalKeyboardKey.keyN) {
        _engine.shiftGear(0);
      }
      return KeyEventResult.handled;
    } else if (event is KeyUpEvent) {
      _heldKeys.remove(key);

      if (key == LogicalKeyboardKey.keyW || key == LogicalKeyboardKey.arrowUp) {
        _engine.setThrottle(0.0);
      } else if (key == LogicalKeyboardKey.keyS ||
          key == LogicalKeyboardKey.arrowDown) {
        _engine.setBrake(0.0);
      } else if (key == LogicalKeyboardKey.shiftLeft ||
          key == LogicalKeyboardKey.shiftRight) {
        _engine.setClutch(0.0);
      } else if (key == LogicalKeyboardKey.keyA ||
          key == LogicalKeyboardKey.arrowLeft ||
          key == LogicalKeyboardKey.keyD ||
          key == LogicalKeyboardKey.arrowRight) {
        _engine.setSteeringAngle(_engine.steeringWheelDeg, grabbed: false);
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _finishSession() {
    if (_hasPoppedResult) return;
    _hasPoppedResult = true;
    _ticker.stop();
    _audio.stopEngineLoop();
    final result = _engine.buildResult();
    if (mounted) {
      Navigator.of(context).pop(result);
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _ticker.dispose();
    _audio.stopEngineLoop();
    _engine.dispose();
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  String _formatClock(double seconds) {
    final mins = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toStringAsFixed(1).padLeft(4, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final rhd = widget.carConfig.rightHandDrive;
    final showHud = widget.carConfig.clutchRealism != ClutchRealism.pro;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _finishSession();
      },
      child: Focus(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: _handleKeyEvent,
        child: Scaffold(
          backgroundColor: Colors.black,
          body: LayoutBuilder(
            builder: (context, constraints) {
              final screenW = constraints.maxWidth;
              final screenH = constraints.maxHeight;
              final wheelDiameter = (screenH * 0.42).clamp(138.0, 210.0);
              final shifterW = (screenW * 0.16).clamp(112.0, 146.0);
              final shifterH = (screenH * 0.36).clamp(132.0, 174.0);

              return Stack(
                fit: StackFit.expand,
                children: [
                  // 1. ISOLATED 60 FPS 2.5D ROAD CANVAS (Zero Widget Rebuilds!)
                  RepaintBoundary(
                    child: CustomPaint(
                      painter: Road3DPainter(engine: _engine),
                      isComplex: true,
                      willChange: true,
                    ),
                  ),

                  // 2. STATIC WINDSHIELD A-PILLARS (Painted Once!)
                  const IgnorePointer(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _WindshieldFramePainter(),
                      ),
                    ),
                  ),

                  // 3. THROTTLED 12 Hz HUD LAYER (Top Bar, Mirror, Crash Banner, Damage, Minimap)
                  ValueListenableBuilder<int>(
                    valueListenable: _engine.hudTick,
                    builder: (context, _, __) {
                      final seg = _engine.currentSegment;
                      final speedAbs = _engine.speedKmh.abs().round();
                      final overSpeed = speedAbs > seg.speedLimitKmh + 5;

                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          if (showHud)
                            Positioned(
                              top: 8,
                              left: 0,
                              right: 0,
                              child: IgnorePointer(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 174,
                                      height: 32,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            Color(0xFF1F2B3D),
                                            Color(0xFF0C121D),
                                          ],
                                        ),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: _engine.isRearClear
                                              ? const Color(0xFF64748B)
                                              : AppTheme.amber,
                                          width: 2.2,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            _engine.isRearClear
                                                ? Icons.visibility_rounded
                                                : Icons.warning_amber_rounded,
                                            size: 14,
                                            color: _engine.isRearClear
                                                ? AppTheme.emerald
                                                : AppTheme.amber,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            _engine.isRearClear
                                                ? 'REAR CLEAR'
                                                : 'TRAFFIC BEHIND',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: 0.5,
                                              color: _engine.isRearClear
                                                  ? AppTheme.textPrimary
                                                  : AppTheme.amber,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppTheme.emerald
                                            .withValues(alpha: 0.92),
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Text(
                                        seg.turnInstruction ??
                                            'Proceed Straight',
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w900,
                                          color: Color(0xFF04140D),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                          // Top-Left Time & Road Pill
                          Positioned(
                            top: 10,
                            left: 14,
                            child: IgnorePointer(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xC70A0F1A),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.14),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _formatClock(_engine.elapsedSeconds),
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w900,
                                            color: Colors.white,
                                            fontFeatures: [
                                              FontFeature.tabularFigures()
                                            ],
                                          ),
                                        ),
                                        Text(
                                          widget.route.isFreeDrive
                                              ? '${_engine.maxDistanceReached.round()}m • Lane ${_engine.currentLaneNumber}'
                                              : '${_engine.maxDistanceReached.round()} / ${widget.route.targetDistanceMeters.round()}m',
                                          style: const TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.accentBlue,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(width: 10),
                                    Container(
                                      width: 1,
                                      height: 24,
                                      color:
                                          Colors.white.withValues(alpha: 0.15),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      seg.roadName,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),

                          // Top-Right Speed Limit, Clutch/Restart, Mute, Finish
                          Positioned(
                            top: 10,
                            right: 14,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: overSpeed
                                        ? AppTheme.dangerRed
                                        : Colors.white,
                                    border: Border.all(
                                      color: AppTheme.dangerRed,
                                      width: 3.4,
                                    ),
                                  ),
                                  child: Text(
                                    '${seg.speedLimitKmh}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w900,
                                      color: overSpeed
                                          ? Colors.white
                                          : Colors.black,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                GestureDetector(
                                  onTap: _engine.isStalled
                                      ? _engine.restartEngine
                                      : null,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _engine.isStalled
                                          ? AppTheme.dangerRed
                                          : const Color(0xC70A0F1A),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: _engine.isStalled
                                            ? Colors.white
                                            : AppTheme.emerald,
                                      ),
                                    ),
                                    child: Text(
                                      _engine.isStalled
                                          ? 'TAP START ENGINE'
                                          : _engine.clutchStatusText,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w900,
                                        color: _engine.isStalled
                                            ? Colors.white
                                            : AppTheme.emerald,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _hudCircleBtn(
                                  icon: _audio.isMuted
                                      ? Icons.volume_off_rounded
                                      : Icons.volume_up_rounded,
                                  onTap: () {
                                    _audio.toggleMute();
                                    _engine.hudTick.value++;
                                  },
                                ),
                                const SizedBox(width: 6),
                                ElevatedButton(
                                  onPressed: _finishSession,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppTheme.dangerRed,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    minimumSize: const Size(0, 32),
                                  ),
                                  child: const Text(
                                    'Finish',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Live GPS Mini-Map (Free Drive only, isolated in RepaintBoundary)
                          if (widget.route.isFreeDrive &&
                              _engine.currentLatLng != null)
                            Positioned(
                              left: 14,
                              top: 60,
                              child: RepaintBoundary(
                                child: LiveMinimapWidget(
                                  currentPosition: _engine.currentLatLng!,
                                  routePoints: widget.mapPolyline,
                                  roadName: seg.roadName,
                                ),
                              ),
                            ),

                          // 8-Zone Damage Silhouette
                          Positioned(
                            right: 14,
                            top: 58,
                            child: IgnorePointer(
                              child: RepaintBoundary(
                                child: DamageHudWidget(
                                  sideDamage: _engine.sideDamage,
                                  totalDamagePercent:
                                      _engine.totalDamagePercent,
                                  width: 44,
                                  height: 72,
                                ),
                              ),
                            ),
                          ),

                          // Crash Registration Alert Banner
                          if (_engine.latestCrashBannerTimer > 0 &&
                              _engine.latestCrash != null)
                            Positioned(
                              top: 76,
                              left: 150,
                              right: 110,
                              child: IgnorePointer(
                                child: Center(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.dangerRed
                                          .withValues(alpha: 0.94),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color:
                                            Colors.white.withValues(alpha: 0.7),
                                        width: 1.4,
                                      ),
                                    ),
                                    child: Text(
                                      'IMPACT: ${_engine.latestCrash!.side.label.toUpperCase()} • ${_engine.latestCrash!.objectType.label} @ ${_engine.latestCrash!.roadName} (${_engine.latestCrash!.impactSpeedKmh.round()} km/h)',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w900,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            )
                          else if (_engine.transientStatusToast != null)
                            Positioned(
                              top: 78,
                              left: 0,
                              right: 0,
                              child: IgnorePointer(
                                child: Center(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xD90A0F1A),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                          color: AppTheme.accentBlue),
                                    ),
                                    child: Text(
                                      _engine.transientStatusToast!,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),

                  // 4. BOTTOM-CENTER: Twin Analog Gauges (Static faces + 60fps needles)
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: AnalogClusterWidget(engine: _engine),
                    ),
                  ),

                  // 5. ISOLATED SPORT STEERING WHEEL
                  Positioned(
                    bottom: 10,
                    left: rhd ? null : 18,
                    right: rhd ? 18 : null,
                    width: wheelDiameter,
                    height: wheelDiameter,
                    child: RepaintBoundary(
                      child: ValueListenableBuilder<double>(
                        valueListenable: _engine.steeringNotifier,
                        builder: (_, angle, __) => SteeringWheelWidget(
                          angleDegrees: angle,
                          onAngleChanged: (deg) =>
                              _engine.setSteeringAngle(deg, grabbed: true),
                          onRelease: () => _engine.setSteeringAngle(
                            _engine.steeringWheelDeg,
                            grabbed: false,
                          ),
                          onHornPressed: _engine.honkHorn,
                        ),
                      ),
                    ),
                  ),

                  // 6. ISOLATED 3D METAL RACING PEDALS
                  Positioned(
                    bottom: 12,
                    left: rhd ? 16 : null,
                    right: rhd ? null : 16,
                    child: RepaintBoundary(
                      child: ValueListenableBuilder<int>(
                        valueListenable: _engine.pedalTick,
                        builder: (_, __, ___) => PedalsPanelWidget(
                          showClutch: !widget.carConfig.gearboxType.isAuto,
                          clutchValue: _engine.clutchPedal,
                          brakeValue: _engine.brakePedal,
                          throttleValue: _engine.throttlePedal,
                          onClutchChanged: _engine.setClutch,
                          onBrakeChanged: _engine.setBrake,
                          onThrottleChanged: _engine.setThrottle,
                        ),
                      ),
                    ),
                  ),

                  // 7. ISOLATED DRAGGABLE H-GATE / AUTOMATIC SHIFTER
                  Positioned(
                    bottom: 14,
                    left: rhd ? (screenW * 0.23).clamp(186.0, 250.0) : null,
                    right: rhd ? null : (screenW * 0.23).clamp(186.0, 250.0),
                    width: shifterW,
                    height: shifterH,
                    child: RepaintBoundary(
                      child: ValueListenableBuilder<int>(
                        valueListenable: _engine.gearNotifier,
                        builder: (_, gear, __) => HGateShifterWidget(
                          gearboxType: widget.carConfig.gearboxType,
                          currentGear: gear,
                          onShift: _engine.shiftGear,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _hudCircleBtn({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: const Color(0xC70A0F1A),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
        ),
        child: Icon(icon, size: 16, color: Colors.white),
      ),
    );
  }
}

class _WindshieldFramePainter extends CustomPainter {
  const _WindshieldFramePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final pillarPaint = Paint()..color = const Color(0xFF0A0E17);

    canvas.drawRect(Rect.fromLTWH(0, 0, w, 7), pillarPaint);

    final leftPillar = Path()
      ..moveTo(0, 0)
      ..lineTo(w * 0.045, 0)
      ..lineTo(w * 0.012, h * 0.88)
      ..lineTo(0, h * 0.88)
      ..close();
    canvas.drawPath(leftPillar, pillarPaint);

    final rightPillar = Path()
      ..moveTo(w, 0)
      ..lineTo(w - w * 0.045, 0)
      ..lineTo(w - w * 0.012, h * 0.88)
      ..lineTo(w, h * 0.88)
      ..close();
    canvas.drawPath(rightPillar, pillarPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}