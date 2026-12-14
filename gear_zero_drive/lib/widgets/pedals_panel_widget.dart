import 'dart:math';
import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

class PedalsPanelWidget extends StatelessWidget {
  final bool showClutch;
  final double clutchValue;
  final double brakeValue;
  final double throttleValue;
  final ValueChanged<double> onClutchChanged;
  final ValueChanged<double> onBrakeChanged;
  final ValueChanged<double> onThrottleChanged;

  const PedalsPanelWidget({
    super.key,
    required this.showClutch,
    required this.clutchValue,
    required this.brakeValue,
    required this.throttleValue,
    required this.onClutchChanged,
    required this.onBrakeChanged,
    required this.onThrottleChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (showClutch) ...[
          _MetalRacingPedal(
            label: 'CLUTCH',
            width: 56,
            height: 92,
            value: clutchValue,
            glowColor: AppTheme.accentBlue,
            isTallGas: false,
            onChanged: onClutchChanged,
          ),
          const SizedBox(width: 8),
        ],
        _MetalRacingPedal(
          label: 'BRAKE',
          width: 60,
          height: 92,
          value: brakeValue,
          glowColor: AppTheme.dangerRed,
          isTallGas: false,
          onChanged: onBrakeChanged,
        ),
        const SizedBox(width: 8),
        _MetalRacingPedal(
          label: 'GAS',
          width: 54,
          height: 118,
          value: throttleValue,
          glowColor: AppTheme.emerald,
          isTallGas: true,
          onChanged: onThrottleChanged,
        ),
      ],
    );
  }
}

class _MetalRacingPedal extends StatelessWidget {
  final String label;
  final double width;
  final double height;
  final double value;
  final Color glowColor;
  final bool isTallGas;
  final ValueChanged<double> onChanged;

  const _MetalRacingPedal({
    required this.label,
    required this.width,
    required this.height,
    required this.value,
    required this.glowColor,
    required this.isTallGas,
    required this.onChanged,
  });

  void _updateFromDy(double dy) {
    final ratio = (0.35 + (dy / height) * 0.65).clamp(0.25, 1.0);
    onChanged(ratio);
  }

  @override
  Widget build(BuildContext context) {
    final pressed = value > 0.05;

    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) => _updateFromDy(e.localPosition.dy),
      onPointerMove: (e) => _updateFromDy(e.localPosition.dy),
      onPointerUp: (_) => onChanged(0.0),
      onPointerCancel: (_) => onChanged(0.0),
      child: AnimatedScale(
        scale: pressed ? 0.92 : 1.0,
        duration: const Duration(milliseconds: 55),
        child: SizedBox(
          width: width,
          height: height,
          child: CustomPaint(
            painter: _RacingPedalPainter(
              label: label,
              value: value,
              glowColor: glowColor,
              isTallGas: isTallGas,
            ),
          ),
        ),
      ),
    );
  }
}

class _RacingPedalPainter extends CustomPainter {
  final String label;
  final double value;
  final Color glowColor;
  final bool isTallGas;

  const _RacingPedalPainter({
    required this.label,
    required this.value,
    required this.glowColor,
    required this.isTallGas,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final pressed = value > 0.05;

    // Steel pedal arm behind the pad
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(w / 2, h * 0.16), width: 12, height: h * 0.34),
        const Radius.circular(4),
      ),
      Paint()..color = const Color(0xFF1E293B),
    );

    // Pedal pad geometry
    final padTop = isTallGas ? 8.0 : 14.0;
    final padRect = Rect.fromLTRB(3, padTop, w - 3, h - 3);
    final padRRect = RRect.fromRectAndRadius(padRect, const Radius.circular(10));

    // Drop shadow
    canvas.drawRRect(
      padRRect.shift(const Offset(0, 4)),
      Paint()..color = Colors.black.withValues(alpha: 0.65),
    );

    // Brushed metallic aluminum body
    canvas.drawRRect(
      padRRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: pressed
              ? [
                  Color.lerp(const Color(0xFF64748B), glowColor, 0.35)!,
                  const Color(0xFF334155),
                  const Color(0xFF1E293B),
                ]
              : const [
                  Color(0xFFCBD5E1),
                  Color(0xFF64748B),
                  Color(0xFF334155),
                ],
        ).createShader(padRect),
    );

    // Active glow border
    canvas.drawRRect(
      padRRect,
      Paint()
        ..color = pressed ? glowColor : const Color(0xFF94A3B8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = pressed ? 2.2 : 1.2,
    );

    // Rubber anti-slip grip slots / drilled holes
    final gripPaint = Paint()..color = const Color(0xFF0F172A);
    final rows = isTallGas ? 5 : 4;
    for (int i = 0; i < rows; i++) {
      final y = padTop + 14 + i * ((h - padTop - 36) / max(1, rows - 1));
      if (isTallGas) {
        // Horizontal slotted sport rubber strips
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(w / 2, y), width: w * 0.58, height: 6),
            const Radius.circular(3),
          ),
          gripPaint,
        );
      } else {
        // Drilled racing holes
        canvas.drawCircle(Offset(w * 0.34, y), 3.6, gripPaint);
        canvas.drawCircle(Offset(w * 0.66, y), 3.6, gripPaint);
      }
    }

    // Bottom pressure fill bar
    if (pressed) {
      final barW = (w - 16) * value.clamp(0.0, 1.0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(8, h - 18, barW, 4),
          const Radius.circular(2),
        ),
        Paint()..color = glowColor,
      );
    }

    // Pedal name label
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          fontSize: 8.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.5,
          color: pressed ? glowColor : const Color(0xFF0F172A),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset((w - tp.width) / 2, h - 13));
  }

  @override
  bool shouldRepaint(covariant _RacingPedalPainter oldDelegate) =>
      oldDelegate.value != value;
}