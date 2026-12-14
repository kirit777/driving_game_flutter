import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/theme/app_theme.dart';
import '../models/car_config.dart';

class HGateShifterWidget extends StatefulWidget {
  final GearboxType gearboxType;
  final int currentGear;
  final ValueChanged<int> onShift;

  const HGateShifterWidget({
    super.key,
    required this.gearboxType,
    required this.currentGear,
    required this.onShift,
  });

  @override
  State<HGateShifterWidget> createState() => _HGateShifterWidgetState();
}

class _HGateShifterWidgetState extends State<HGateShifterWidget> {
  // Normalized knob coordinates inside gate plate: x in [0..1], y in [0..1]
  Offset _knobNorm = const Offset(0.18, 0.18);
  bool _isDragging = false;
  int _lastHapticGear = -99;

  bool get _isAuto => widget.gearboxType.isAuto;
  bool get _hasSixth => widget.gearboxType.maxForwardGears >= 6;

  /// Normalized column X coordinates for the vertical gear gates
  List<double> get _columns =>
      _hasSixth ? const [0.15, 0.38, 0.62, 0.85] : const [0.18, 0.50, 0.82];

  static const double _topY = 0.17;
  static const double _midY = 0.50;
  static const double _botY = 0.83;

  Map<int, Offset> get _gearSlots {
    if (_isAuto) {
      return const {
        -1: Offset(0.50, 0.20), // R (top)
        0: Offset(0.50, 0.50),  // N (middle)
        1: Offset(0.50, 0.80),  // D (bottom)
      };
    }

    final c = _columns;
    if (_hasSixth) {
      return {
        1: Offset(c[0], _topY),
        2: Offset(c[0], _botY),
        3: Offset(c[1], _topY),
        4: Offset(c[1], _botY),
        5: Offset(c[2], _topY),
        6: Offset(c[2], _botY),
        -1: Offset(c[3], _topY), // R on top-right
        0: Offset(c[1], _midY),  // Neutral center
      };
    } else {
      return {
        1: Offset(c[0], _topY),
        2: Offset(c[0], _botY),
        3: Offset(c[1], _topY),
        4: Offset(c[1], _botY),
        5: Offset(c[2], _topY),
        -1: Offset(c[2], _botY), // R on bottom-right
        0: Offset(c[1], _midY),  // Neutral center
      };
    }
  }

  @override
  void initState() {
    super.initState();
    _knobNorm = _slotForGear(widget.currentGear);
  }

  @override
  void didUpdateWidget(covariant HGateShifterWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isDragging &&
        (oldWidget.currentGear != widget.currentGear ||
            oldWidget.gearboxType != widget.gearboxType)) {
      _knobNorm = _slotForGear(widget.currentGear);
    }
  }

  Offset _slotForGear(int gear) {
    if (_isAuto) {
      final key = gear >= 1 ? 1 : gear;
      return _gearSlots[key] ?? const Offset(0.5, 0.80);
    }
    return _gearSlots[gear] ?? const Offset(0.5, _midY);
  }

  /// Constrains finger movement strictly to the physical H-Gate channels
  Offset _constrainToGate(Offset rawNorm) {
    final x = rawNorm.dx.clamp(0.08, 0.92);
    final y = rawNorm.dy.clamp(_topY, _botY);

    if (_isAuto) {
      return Offset(0.50, y.clamp(0.20, 0.80));
    }

    // Distance to the horizontal neutral crossbar
    final distToNeutralBar = (y - _midY).abs();

    // Find closest vertical gate column
    double nearestColX = _columns.first;
    double bestColDist = (x - nearestColX).abs();
    for (final cx in _columns) {
      final d = (x - cx).abs();
      if (d < bestColDist) {
        bestColDist = d;
        nearestColX = cx;
      }
    }

    // If inside the neutral horizontal corridor, glide horizontally freely
    if (distToNeutralBar < 0.13 && bestColDist > 0.06) {
      return Offset(x.clamp(_columns.first, _columns.last), _midY);
    }

    // Otherwise stay locked inside the nearest vertical channel
    // (For 6-speed, column 3 only goes up to R, not down)
    double clampedY = y;
    if (_hasSixth && nearestColX == _columns.last) {
      clampedY = y.clamp(_topY, _midY);
    }

    // If knob is currently deep inside another vertical slot, force it through neutral first
    final currentlyInVerticalSlot = (_knobNorm.dy - _midY).abs() > 0.14;
    if (currentlyInVerticalSlot && (nearestColX - _knobNorm.dx).abs() > 0.12) {
      // Guide knob smoothly toward neutral before switching columns
      return Offset(_knobNorm.dx, y);
    }

    return Offset(nearestColX, clampedY);
  }

  int _detectGearFromNorm(Offset pos) {
    if (_isAuto) {
      if (pos.dy < 0.35) return -1;
      if (pos.dy > 0.65) return 1;
      return 0;
    }

    // Inside horizontal neutral channel
    if ((pos.dy - _midY).abs() < 0.16) return 0;

    int closestGear = 0;
    double bestDist = double.infinity;
    _gearSlots.forEach((gear, slot) {
      if (gear == 0) return;
      final d = (pos - slot).distance;
      if (d < bestDist) {
        bestDist = d;
        closestGear = gear;
      }
    });

    return bestDist < 0.24 ? closestGear : 0;
  }

  void _updateDrag(Offset localPos, Size size) {
    final norm = Offset(localPos.dx / size.width, localPos.dy / size.height);
    final constrained = _constrainToGate(norm);
    final hoveredGear = _detectGearFromNorm(constrained);

    setState(() {
      _knobNorm = constrained;
    });

    // Live gear engagement when dragged fully into a slot
    if (hoveredGear != _lastHapticGear &&
        (constrained - _slotForGear(hoveredGear)).distance < 0.11) {
      _lastHapticGear = hoveredGear;
      HapticFeedback.selectionClick();
      widget.onShift(hoveredGear);
    }
  }

  void _finishDrag() {
    final finalGear = _detectGearFromNorm(_knobNorm);
    HapticFeedback.mediumImpact();
    widget.onShift(finalGear);
    setState(() {
      _isDragging = false;
      _knobNorm = _slotForGear(finalGear);
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final size = Size(w, h);

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: (details) {
            setState(() => _isDragging = true);
            _updateDrag(details.localPosition, size);
          },
          onPanUpdate: (details) => _updateDrag(details.localPosition, size),
          onPanEnd: (_) => _finishDrag(),
          onPanCancel: _finishDrag,
          child: CustomPaint(
            size: size,
            painter: _RealisticGearboxPainter(
              isAuto: _isAuto,
              hasSixth: _hasSixth,
              columns: _columns,
              gearSlots: _gearSlots,
              currentGear: widget.currentGear,
              knobNorm: _knobNorm,
              isDragging: _isDragging,
            ),
          ),
        );
      },
    );
  }
}

class _RealisticGearboxPainter extends CustomPainter {
  final bool isAuto;
  final bool hasSixth;
  final List<double> columns;
  final Map<int, Offset> gearSlots;
  final int currentGear;
  final Offset knobNorm;
  final bool isDragging;

  const _RealisticGearboxPainter({
    required this.isAuto,
    required this.hasSixth,
    required this.columns,
    required this.gearSlots,
    required this.currentGear,
    required this.knobNorm,
    required this.isDragging,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Rect.fromLTWH(0, 0, w, h);

    // 1. Center Console Carbon / Leather Bezel Housing
    final outerRRect = RRect.fromRectAndRadius(rect, const Radius.circular(18));
    canvas.drawRRect(
      outerRRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF283347), Color(0xFF0E1420), Color(0xFF1C2536)],
        ).createShader(rect),
    );
    canvas.drawRRect(
      outerRRect,
      Paint()
        ..color = const Color(0xFF475569)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    // 2. Brushed Aluminum Inner Shift Gate Plate
    final plateRect = rect.deflate(6);
    final plateRRect =
        RRect.fromRectAndRadius(plateRect, const Radius.circular(13));
    canvas.drawRRect(
      plateRRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF3B475C), Color(0xFF1F2937), Color(0xFF111827)],
        ).createShader(plateRect),
    );

    // Corner hex bolts for mechanical realism
    final boltPaint = Paint()..color = const Color(0xFF94A3B8);
    for (final pt in [
      Offset(plateRect.left + 7, plateRect.top + 7),
      Offset(plateRect.right - 7, plateRect.top + 7),
      Offset(plateRect.left + 7, plateRect.bottom - 7),
      Offset(plateRect.right - 7, plateRect.bottom - 7),
    ]) {
      canvas.drawCircle(pt, 2.2, boltPaint);
    }

    // 3. Recessed Black Mechanical Gate Tracks
    final slotTrackWidth = isAuto ? 14.0 : 11.0;
    final trackGlowPaint = Paint()
      ..color = const Color(0xFF64748B).withValues(alpha: 0.45)
      ..strokeWidth = slotTrackWidth + 3.0
      ..strokeCap = StrokeCap.round;
    final trackPaint = Paint()
      ..color = const Color(0xFF05080F)
      ..strokeWidth = slotTrackWidth
      ..strokeCap = StrokeCap.round;

    if (isAuto) {
      final pTop = Offset(w * 0.50, h * 0.20);
      final pBot = Offset(w * 0.50, h * 0.80);
      canvas.drawLine(pTop, pBot, trackGlowPaint);
      canvas.drawLine(pTop, pBot, trackPaint);

      // Draw R / N / D illuminated labels along side of rail
      for (final entry in [
        (-1, 'R', 0.20, AppTheme.dangerRed),
        (0, 'N', 0.50, AppTheme.amber),
        (1, 'D', 0.80, AppTheme.emerald),
      ]) {
        final (gearVal, label, yNorm, activeColor) = entry;
        final isSel = gearVal == 1 ? currentGear >= 1 : currentGear == gearVal;
        final tp = TextPainter(
          text: TextSpan(
            text: label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: isSel ? activeColor : const Color(0xFF64748B),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(w * 0.20 - tp.width / 2, h * yNorm - tp.height / 2));

        // Status LED dot on right side
        canvas.drawCircle(
          Offset(w * 0.80, h * yNorm),
          isSel ? 4.5 : 3.0,
          Paint()..color = isSel ? activeColor : const Color(0xFF1E293B),
        );
      }
    } else {
      // Horizontal neutral crossbar
      final leftBar = Offset(w * columns.first, h * 0.50);
      final rightBar = Offset(w * columns.last, h * 0.50);
      canvas.drawLine(leftBar, rightBar, trackGlowPaint);

      // Vertical gate channels
      for (int i = 0; i < columns.length; i++) {
        final cx = w * columns[i];
        final topPt = Offset(cx, h * 0.17);
        final botPt = (hasSixth && i == columns.length - 1)
            ? Offset(cx, h * 0.50)
            : Offset(cx, h * 0.83);
        canvas.drawLine(topPt, botPt, trackGlowPaint);
      }

      // Draw crisp black inner channels on top of bevel
      canvas.drawLine(leftBar, rightBar, trackPaint);
      for (int i = 0; i < columns.length; i++) {
        final cx = w * columns[i];
        final topPt = Offset(cx, h * 0.17);
        final botPt = (hasSixth && i == columns.length - 1)
            ? Offset(cx, h * 0.50)
            : Offset(cx, h * 0.83);
        canvas.drawLine(topPt, botPt, trackPaint);
      }

      // Engraved gear labels above top row and below bottom row
      gearSlots.forEach((gear, pos) {
        if (gear == 0) return;
        final label = gear == -1 ? 'R' : '$gear';
        final isSel = currentGear == gear;
        final isTop = pos.dy < 0.5;
        final labelColor = isSel
            ? (gear == -1 ? AppTheme.dangerRed : AppTheme.accentBlue)
            : const Color(0xFFCBD5E1);

        final tp = TextPainter(
          text: TextSpan(
            text: label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w900,
              color: labelColor,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        final lx = pos.dx * w - tp.width / 2;
        final ly = isTop ? (pos.dy * h - 20) : (pos.dy * h + 8);
        tp.paint(canvas, Offset(lx, ly.clamp(6.0, h - 18.0)));
      });
    }

    // 4. Leather Boot Base + Angled Chrome Steel Shift Shaft
    final baseCenter = Offset(w * 0.50, h * 0.50);
    final knobCenter = Offset(knobNorm.dx * w, knobNorm.dy * h);

    // Subtle dark leather boot rings around shaft root
    canvas.drawCircle(
      Offset.lerp(baseCenter, knobCenter, 0.28)!,
      isAuto ? 14 : 13,
      Paint()..color = const Color(0xFF0A0E17).withValues(alpha: 0.72),
    );
    canvas.drawCircle(
      Offset.lerp(baseCenter, knobCenter, 0.52)!,
      isAuto ? 10 : 9,
      Paint()
        ..color = const Color(0xFF1E293B).withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Metallic chrome shaft connecting boot to knob
    canvas.drawLine(
      Offset.lerp(baseCenter, knobCenter, 0.25)!,
      knobCenter,
      Paint()
        ..color = const Color(0xFFCBD5E1)
        ..strokeWidth = 5.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      Offset.lerp(baseCenter, knobCenter, 0.25)!,
      knobCenter,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.6)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );

    // 5. 3D Shaded Leather & Chrome Shift Knob (Draggable Handle)
    final knobRadius = isAuto ? 18.0 : 17.5;

    // Drop shadow under knob
    canvas.drawCircle(
      knobCenter.translate(2, 5),
      knobRadius + 1,
      Paint()..color = Colors.black.withValues(alpha: 0.58),
    );

    if (isAuto) {
      // Automatic T-bar leather grip handle
      final tRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: knobCenter, width: w * 0.56, height: 24),
        const Radius.circular(9),
      );
      canvas.drawRRect(
        tRect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF475569), Color(0xFF1E293B), Color(0xFF0F172A)],
          ).createShader(tRect.outerRect),
      );
      canvas.drawRRect(
        tRect,
        Paint()
          ..color = isDragging ? AppTheme.accentBlue : const Color(0xFF94A3B8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = isDragging ? 2.0 : 1.2,
      );
      // Center chrome trim bar
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: knobCenter, width: w * 0.22, height: 8),
          const Radius.circular(4),
        ),
        Paint()..color = const Color(0xFFCBD5E1),
      );
    } else {
      // Round spherical 3D racing shift knob
      canvas.drawCircle(
        knobCenter,
        knobRadius,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.35, -0.40),
            colors: [
              const Color(0xFF64748B),
              const Color(0xFF1E293B),
              const Color(0xFF090D16),
            ],
          ).createShader(Rect.fromCircle(center: knobCenter, radius: knobRadius)),
      );

      // Chrome collar ring (glows cyan while dragging)
      canvas.drawCircle(
        knobCenter,
        knobRadius,
        Paint()
          ..color = isDragging ? AppTheme.accentBlue : const Color(0xFF94A3B8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = isDragging ? 2.4 : 1.4,
      );

      // Center medallion showing currently engaged gear
      final activeText = currentGear == -1
          ? 'R'
          : (currentGear == 0 ? 'N' : '$currentGear');
      final tp = TextPainter(
        text: TextSpan(
          text: activeText,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w900,
            color: currentGear == -1 ? AppTheme.dangerRed : Colors.white,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(knobCenter.dx - tp.width / 2, knobCenter.dy - tp.height / 2),
      );
    }

    // Subtle bottom hint
    final hintTp = TextPainter(
      text: TextSpan(
        text: isDragging ? 'RELEASE TO LOCK' : 'DRAG GEAR',
        style: TextStyle(
          fontSize: 7.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.7,
          color: isDragging ? AppTheme.accentBlue : const Color(0xFF64748B),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    hintTp.paint(
      canvas,
      Offset((w - hintTp.width) / 2, h - 10),
    );
  }

  @override
  bool shouldRepaint(covariant _RealisticGearboxPainter oldDelegate) => true;
}