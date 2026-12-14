import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../models/crash_record.dart';

class DamageHudWidget extends StatelessWidget {
  final Map<CrashSide, double> sideDamage;
  final double totalDamagePercent;
  final double width;
  final double height;

  const DamageHudWidget({
    super.key,
    required this.sideDamage,
    required this.totalDamagePercent,
    this.width = 58,
    this.height = 96,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width + 16,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.bgDark.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: totalDamagePercent > 50
              ? AppTheme.dangerRed.withValues(alpha: 0.8)
              : AppTheme.border,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: width,
            height: height,
            child: CustomPaint(
              painter: _CarDamagePainter(sideDamage: sideDamage),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            'DMG ${totalDamagePercent.round()}%',
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              color: totalDamagePercent == 0
                  ? AppTheme.emerald
                  : (totalDamagePercent < 50
                      ? AppTheme.amber
                      : AppTheme.dangerRed),
            ),
          ),
        ],
      ),
    );
  }
}

class _CarDamagePainter extends CustomPainter {
  final Map<CrashSide, double> sideDamage;

  const _CarDamagePainter({required this.sideDamage});

  Color _zoneColor(CrashSide side) {
    final dmg = sideDamage[side] ?? 0.0;
    if (dmg <= 0.01) return AppTheme.emerald.withValues(alpha: 0.65);
    if (dmg < 0.5) return AppTheme.amber;
    return AppTheme.dangerRed;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Base chassis outline
    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.18, h * 0.10, w * 0.64, h * 0.80),
      Radius.circular(w * 0.20),
    );
    canvas.drawRRect(bodyRect, Paint()..color = const Color(0xFF1E293B));
    canvas.drawRRect(
      bodyRect,
      Paint()
        ..color = const Color(0xFF475569)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Windshield & rear glass
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.26, h * 0.27, w * 0.48, h * 0.16),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFF0F172A),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.28, h * 0.60, w * 0.44, h * 0.13),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFF0F172A),
    );

    // 8 Directional Impact Indicators
    void drawBar(Rect rect, CrashSide side) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(2.5)),
        Paint()..color = _zoneColor(side),
      );
    }

    // Front Bumper
    drawBar(Rect.fromLTWH(w * 0.30, h * 0.03, w * 0.40, h * 0.06), CrashSide.front);
    // Front-Left & Front-Right Fenders
    drawBar(Rect.fromLTWH(w * 0.07, h * 0.08, w * 0.12, h * 0.18), CrashSide.frontLeft);
    drawBar(Rect.fromLTWH(w * 0.81, h * 0.08, w * 0.12, h * 0.18), CrashSide.frontRight);
    // Left & Right Doors
    drawBar(Rect.fromLTWH(w * 0.05, h * 0.32, w * 0.11, h * 0.34), CrashSide.left);
    drawBar(Rect.fromLTWH(w * 0.84, h * 0.32, w * 0.11, h * 0.34), CrashSide.right);
    // Rear-Left & Rear-Right Quarters
    drawBar(Rect.fromLTWH(w * 0.07, h * 0.72, w * 0.12, h * 0.18), CrashSide.rearLeft);
    drawBar(Rect.fromLTWH(w * 0.81, h * 0.72, w * 0.12, h * 0.18), CrashSide.rearRight);
    // Rear Bumper
    drawBar(Rect.fromLTWH(w * 0.30, h * 0.91, w * 0.40, h * 0.06), CrashSide.rear);
  }

  @override
  bool shouldRepaint(covariant _CarDamagePainter oldDelegate) => true;
}