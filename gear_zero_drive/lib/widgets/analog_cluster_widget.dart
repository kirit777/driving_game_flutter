import 'dart:math';
import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../engine/car_physics_engine.dart';

class AnalogClusterWidget extends StatelessWidget {
  final CarPhysicsEngine engine;

  const AnalogClusterWidget({
    super.key,
    required this.engine,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 118,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1A2230), Color(0xFF0A0E16)],
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(36)),
        border: Border.all(color: const Color(0xFF334155), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.72),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Left Analog Dial: Tachometer (Static cached face + 60fps needle only)
          SizedBox(
            width: 96,
            height: 96,
            child: Stack(
              fit: StackFit.expand,
              children: [
                const RepaintBoundary(
                  child: CustomPaint(
                    painter: _StaticDialFacePainter(
                      maxValue: 7.0,
                      majorStep: 1.0,
                      redlineStart: 5.5,
                      unitLabel: 'x1000 RPM',
                      accentColor: AppTheme.accentBlue,
                    ),
                  ),
                ),
                RepaintBoundary(
                  child: CustomPaint(
                    painter: _LiveNeedlePainter(
                      engine: engine,
                      isRpm: true,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Center Digital Cockpit LCD & Blinkers (Updates at lightweight 12 Hz)
          ValueListenableBuilder<int>(
            valueListenable: engine.hudTick,
            builder: (context, _, __) {
              final seg = engine.currentSegment;
              final speedAbs = engine.speedKmh.abs().round();
              final overSpeed = speedAbs > seg.speedLimitKmh + 5;
              final blinkOn = (engine.signalBlinkClock * 2.6).floor().isEven;

              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _blinkerIcon(
                          Icons.arrow_left_rounded,
                          engine.leftSignalOn && blinkOn,
                          engine.toggleLeftSignal,
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: engine.toggleHandbrake,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: engine.handbrakeEngaged
                                  ? AppTheme.dangerRed.withValues(alpha: 0.25)
                                  : Colors.black38,
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(
                                color: engine.handbrakeEngaged
                                    ? AppTheme.dangerRed
                                    : const Color(0xFF334155),
                              ),
                            ),
                            child: Text(
                              '(P)',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w900,
                                color: engine.handbrakeEngaged
                                    ? AppTheme.dangerRed
                                    : AppTheme.textMuted,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _blinkerIcon(
                          Icons.arrow_right_rounded,
                          engine.rightSignalOn && blinkOn,
                          engine.toggleRightSignal,
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Container(
                      width: 68,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF060B12),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: engine.isStalled
                              ? AppTheme.dangerRed
                              : AppTheme.accentBlue.withValues(alpha: 0.55),
                        ),
                      ),
                      child: Column(
                        children: [
                          Text(
                            engine.isStalled ? 'ERR' : engine.gearDisplayLabel,
                            style: TextStyle(
                              fontSize: 18,
                              height: 1.05,
                              fontWeight: FontWeight.w900,
                              color: engine.isStalled
                                  ? AppTheme.dangerRed
                                  : (engine.gearDisplayLabel == 'R'
                                      ? AppTheme.amber
                                      : AppTheme.accentBlue),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$speedAbs KM/H',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: overSpeed
                                  ? AppTheme.dangerRed
                                  : AppTheme.textSecondary,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),

          // Right Analog Dial: Speedometer (Static cached face + 60fps needle only)
          SizedBox(
            width: 96,
            height: 96,
            child: Stack(
              fit: StackFit.expand,
              children: [
                const RepaintBoundary(
                  child: CustomPaint(
                    painter: _StaticDialFacePainter(
                      maxValue: 160.0,
                      majorStep: 20.0,
                      redlineStart: 120.0,
                      unitLabel: 'KM/H',
                      accentColor: AppTheme.emerald,
                    ),
                  ),
                ),
                RepaintBoundary(
                  child: CustomPaint(
                    painter: _LiveNeedlePainter(
                      engine: engine,
                      isRpm: false,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _blinkerIcon(IconData icon, bool lit, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Icon(
        icon,
        size: 24,
        color: lit ? const Color(0xFF22C55E) : const Color(0xFF334155),
      ),
    );
  }
}

/// Painted ONCE and cached by RepaintBoundary — zero per-frame TextPainter overhead
class _StaticDialFacePainter extends CustomPainter {
  final double maxValue;
  final double majorStep;
  final double redlineStart;
  final String unitLabel;
  final Color accentColor;

  const _StaticDialFacePainter({
    required this.maxValue,
    required this.majorStep,
    required this.redlineStart,
    required this.unitLabel,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.48;
    const startAngle = 135 * pi / 180;
    const sweepAngle = 270 * pi / 180;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF64748B), Color(0xFF1E293B), Color(0xFF475569)],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );

    canvas.drawCircle(
      center,
      radius * 0.90,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF141C2B), Color(0xFF070B12)],
        ).createShader(Rect.fromCircle(center: center, radius: radius * 0.90)),
    );

    final redStartRatio = (redlineStart / maxValue).clamp(0.0, 1.0);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.78),
      startAngle,
      sweepAngle * redStartRatio,
      false,
      Paint()
        ..color = accentColor.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.78),
      startAngle + sweepAngle * redStartRatio,
      sweepAngle * (1.0 - redStartRatio),
      false,
      Paint()
        ..color = AppTheme.dangerRed.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.0,
    );

    final majorCount = (maxValue / majorStep).round();
    final totalMinor = majorCount * 2;
    for (int i = 0; i <= totalMinor; i++) {
      final ratio = i / totalMinor;
      final angle = startAngle + sweepAngle * ratio;
      final isMajor = i.isEven;
      final inRed = ratio >= redStartRatio;

      final outerR = radius * 0.84;
      final innerR = isMajor ? radius * 0.69 : radius * 0.76;

      canvas.drawLine(
        Offset(
            center.dx + cos(angle) * innerR, center.dy + sin(angle) * innerR),
        Offset(
            center.dx + cos(angle) * outerR, center.dy + sin(angle) * outerR),
        Paint()
          ..color = inRed
              ? AppTheme.dangerRed
              : (isMajor ? Colors.white : const Color(0xFF64748B))
          ..strokeWidth = isMajor ? 1.8 : 1.0,
      );

      if (isMajor) {
        final tickVal = (i ~/ 2) * majorStep;
        final tp = TextPainter(
          text: TextSpan(
            text: '${tickVal.round()}',
            style: TextStyle(
              fontSize: majorStep < 5 ? 8.5 : 7.0,
              fontWeight: FontWeight.w800,
              color: inRed ? AppTheme.dangerRed : const Color(0xFFCBD5E1),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        final textR = radius * 0.54;
        tp.paint(
          canvas,
          Offset(
            center.dx + cos(angle) * textR - tp.width / 2,
            center.dy + sin(angle) * textR - tp.height / 2,
          ),
        );
      }
    }

    final unitTp = TextPainter(
      text: TextSpan(
        text: unitLabel,
        style: const TextStyle(
          fontSize: 6.5,
          fontWeight: FontWeight.w700,
          color: Color(0xFF94A3B8),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    unitTp.paint(
      canvas,
      Offset(center.dx - unitTp.width / 2, center.dy + radius * 0.34),
    );
  }

  @override
  bool shouldRepaint(covariant _StaticDialFacePainter oldDelegate) => false;
}

/// Draws ONLY the moving needle at 60 FPS with pre-allocated Paints
class _LiveNeedlePainter extends CustomPainter {
  final CarPhysicsEngine engine;
  final bool isRpm;

  final Paint _glowPaint = Paint()
    ..color = const Color(0x73FF3B30)
    ..strokeWidth = 5.0
    ..strokeCap = StrokeCap.round;
  final Paint _needlePaint = Paint()
    ..color = const Color(0xFFFF453A)
    ..strokeWidth = 2.2
    ..strokeCap = StrokeCap.round;
  final Paint _capOuter = Paint()..color = const Color(0xFF334155);
  final Paint _capInner = Paint()..color = const Color(0xFF0F172A);

  _LiveNeedlePainter({
    required this.engine,
    required this.isRpm,
  }) : super(repaint: engine);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.48;
    const startAngle = 135 * pi / 180;
    const sweepAngle = 270 * pi / 180;

    final ratio = isRpm
        ? (engine.rpm / 7000.0).clamp(0.0, 1.0)
        : (engine.speedKmh.abs() / 160.0).clamp(0.0, 1.0);
    final angle = startAngle + sweepAngle * ratio;

    final tip = Offset(
      center.dx + cos(angle) * (radius * 0.76),
      center.dy + sin(angle) * (radius * 0.76),
    );
    final tail = Offset(
      center.dx - cos(angle) * (radius * 0.16),
      center.dy - sin(angle) * (radius * 0.16),
    );

    canvas.drawLine(tail, tip, _glowPaint);
    canvas.drawLine(tail, tip, _needlePaint);
    canvas.drawCircle(center, radius * 0.14, _capOuter);
    canvas.drawCircle(center, radius * 0.08, _capInner);
  }

  @override
  bool shouldRepaint(covariant _LiveNeedlePainter oldDelegate) => false;
}