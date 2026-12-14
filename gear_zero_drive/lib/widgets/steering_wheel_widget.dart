import 'dart:math';
import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../engine/car_physics_engine.dart';

class SteeringWheelWidget extends StatefulWidget {
  final double angleDegrees;
  final ValueChanged<double> onAngleChanged;
  final VoidCallback onRelease;
  final VoidCallback onHornPressed;

  const SteeringWheelWidget({
    super.key,
    required this.angleDegrees,
    required this.onAngleChanged,
    required this.onRelease,
    required this.onHornPressed,
  });

  @override
  State<SteeringWheelWidget> createState() => _SteeringWheelWidgetState();
}

class _SteeringWheelWidgetState extends State<SteeringWheelWidget> {
  double? _lastPointerAngleRad;
  double _currentAngleDeg = 0.0;

  @override
  void didUpdateWidget(covariant SteeringWheelWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_lastPointerAngleRad == null) {
      _currentAngleDeg = widget.angleDegrees;
    }
  }

  void _handlePanStart(DragStartDetails details, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final pos = details.localPosition - center;
    _lastPointerAngleRad = atan2(pos.dy, pos.dx);
    _currentAngleDeg = widget.angleDegrees;
  }

  void _handlePanUpdate(DragUpdateDetails details, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final pos = details.localPosition - center;
    if (pos.distance < 10) return;

    final newRad = atan2(pos.dy, pos.dx);
    if (_lastPointerAngleRad != null) {
      double deltaRad = newRad - _lastPointerAngleRad!;
      while (deltaRad > pi) {
        deltaRad -= 2 * pi;
      }
      while (deltaRad < -pi) {
        deltaRad += 2 * pi;
      }

      final deltaDeg = deltaRad * (180.0 / pi) * 1.4;
      _currentAngleDeg = (_currentAngleDeg + deltaDeg).clamp(
        -CarPhysicsEngine.maxSteeringWheelDeg,
        CarPhysicsEngine.maxSteeringWheelDeg,
      );
      widget.onAngleChanged(_currentAngleDeg);
    }
    _lastPointerAngleRad = newRad;
  }

  void _handlePanEnd() {
    _lastPointerAngleRad = null;
    widget.onRelease();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wheelSize = min(constraints.maxWidth, constraints.maxHeight);
        return Center(
          child: SizedBox(
            width: wheelSize,
            height: wheelSize,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (d) => _handlePanStart(d, Size(wheelSize, wheelSize)),
              onPanUpdate: (d) =>
                  _handlePanUpdate(d, Size(wheelSize, wheelSize)),
              onPanEnd: (_) => _handlePanEnd(),
              onPanCancel: _handlePanEnd,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Transform.rotate(
                    angle: widget.angleDegrees * pi / 180.0,
                    child: CustomPaint(
                      size: Size(wheelSize, wheelSize),
                      painter: _SportSteeringWheelPainter(),
                    ),
                  ),
                  // Center horn medallion
                  GestureDetector(
                    onTap: widget.onHornPressed,
                    child: Container(
                      width: wheelSize * 0.27,
                      height: wheelSize * 0.27,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const RadialGradient(
                          colors: [Color(0xFF283449), Color(0xFF0E1523)],
                        ),
                        border: Border.all(
                          color: const Color(0xFF94A3B8),
                          width: 1.8,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.6),
                            blurRadius: 6,
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.campaign_rounded,
                        size: wheelSize * 0.13,
                        color: AppTheme.accentBlue,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SportSteeringWheelPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.43;
    final rimThickness = size.width * 0.115;

    // Grounded drop shadow
    canvas.drawCircle(
      center.translate(0, 5),
      radius,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = rimThickness + 4,
    );

    // Metallic 3-spoke core
    final spokePaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF94A3B8), Color(0xFF334155)],
      ).createShader(Rect.fromCircle(center: center, radius: radius))
      ..strokeWidth = size.width * 0.095
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
      center,
      Offset(center.dx - radius * 0.90, center.dy + radius * 0.08),
      spokePaint,
    );
    canvas.drawLine(
      center,
      Offset(center.dx + radius * 0.90, center.dy + radius * 0.08),
      spokePaint,
    );
    canvas.drawLine(
      center,
      Offset(center.dx, center.dy + radius * 0.90),
      spokePaint,
    );

    // Cutout sport accents inside spokes
    final cutPaint = Paint()
      ..color = const Color(0xFF0F172A)
      ..strokeWidth = size.width * 0.028
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(center.dx - radius * 0.42, center.dy + radius * 0.04),
      Offset(center.dx - radius * 0.72, center.dy + radius * 0.06),
      cutPaint,
    );
    canvas.drawLine(
      Offset(center.dx + radius * 0.42, center.dy + radius * 0.04),
      Offset(center.dx + radius * 0.72, center.dy + radius * 0.06),
      cutPaint,
    );

    // Outer stitched black leather rim
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = const Color(0xFF131924)
        ..style = PaintingStyle.stroke
        ..strokeWidth = rimThickness,
    );

    // Subtle 3D specular rim highlight
    canvas.drawCircle(
      center,
      radius - rimThickness * 0.18,
      Paint()
        ..color = const Color(0xFF475569).withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Sport leather side grip pads at 9-o'clock & 3-o'clock
    final gripPaint = Paint()
      ..color = const Color(0xFF283447)
      ..style = PaintingStyle.stroke
      ..strokeWidth = rimThickness * 0.92
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -0.38,
      0.76,
      false,
      gripPaint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      pi - 0.38,
      0.76,
      false,
      gripPaint,
    );

    // Red motorsport 12-o'clock centering stripe
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -pi / 2 - 0.10,
      0.20,
      false,
      Paint()
        ..color = AppTheme.dangerRed
        ..style = PaintingStyle.stroke
        ..strokeWidth = rimThickness * 0.96,
    );

    // Hub housing
    canvas.drawCircle(
      center,
      radius * 0.36,
      Paint()..color = const Color(0xFF1A2333),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}