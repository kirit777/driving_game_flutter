import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'car_physics_engine.dart';
import 'traffic_ai_manager.dart';

class _ProjectedSlice {
  double y = 0;
  double centerX = 0;
  double halfRoadW = 0;
  double scale = 0;
  double worldZ = 0;
  int segIndex = 0;
}

class Road3DPainter extends CustomPainter {
  static const int _drawSlices = 36;
  static const double _sliceStepMeters = 4.6;

  final CarPhysicsEngine engine;

  // Reusable projection buffer & Path (0 allocations per frame)
  final List<_ProjectedSlice> _slices =
      List.generate(_drawSlices + 1, (_) => _ProjectedSlice());
  final Path _path = Path();
  final List<TrafficCar> _visibleCars = [];

  // Cached GPU Picture & size-dependent shaders
  Size _cachedSize = Size.zero;
  ui.Picture? _skylinePicture;
  final Paint _skyPaint = Paint();
  final Paint _hoodPaint = Paint();
  final Paint _dashPaint = Paint();
  final Paint _flashPaint = Paint();

  // Pre-allocated static Paints
  final Paint _grassA = Paint()..color = const Color(0xFF1F4E3D);
  final Paint _grassB = Paint()..color = const Color(0xFF255C48);
  final Paint _walkA = Paint()..color = const Color(0xFF64748B);
  final Paint _walkB = Paint()..color = const Color(0xFF718096);
  final Paint _asphaltA = Paint()..color = const Color(0xFF2B3444);
  final Paint _asphaltB = Paint()..color = const Color(0xFF323C4E);
  final Paint _curbRed = Paint()..color = const Color(0xFFDC2626);
  final Paint _curbWhite = Paint()..color = const Color(0xFFF8FAFC);
  final Paint _curbSlate = Paint()..color = const Color(0xFF475569);
  final Paint _curbLight = Paint()..color = const Color(0xFFE2E8F0);
  final Paint _amberLine = Paint()..color = const Color(0xFFFBBF24);
  final Paint _whiteLine = Paint()..color = const Color(0xFFF1F5F9);
  final Paint _polePaint = Paint()..color = const Color(0xFF475569);
  final Paint _trunkPaint = Paint()..color = const Color(0xFF5C4033);
  final Paint _crownDark = Paint()..color = const Color(0xFF15803D);
  final Paint _crownLight = Paint()..color = const Color(0xFF22C55E);
  final Paint _bldgA = Paint()..color = const Color(0xFF334155);
  final Paint _bldgB = Paint()..color = const Color(0xFF475569);
  final Paint _bldgGlass = Paint()..color = const Color(0x6B93C5FD);

  // Reusable car paints
  final Paint _shadowPaint = Paint()..color = const Color(0x80000000);
  final Paint _tirePaint = Paint()..color = const Color(0xFF090D14);
  final Paint _carBodyPaint = Paint();
  final Paint _carHighlightPaint = Paint();
  final Paint _carGlassPaint = Paint()..color = const Color(0xFF2B4366);
  final Paint _taxiSignPaint = Paint()..color = const Color(0xFFFEF08A);
  final Paint _headlightPaint = Paint()..color = Colors.white;
  final Paint _headGlowPaint = Paint()..color = const Color(0x66FEF9C3);
  final Paint _tailPaint = Paint()..color = const Color(0xFFDC2626);
  final Paint _brakePaint = Paint()..color = const Color(0xFFFF1E1E);
  final Paint _brakeGlowPaint = Paint()..color = const Color(0x78EF4444);
  final Paint _signalPaint = Paint()..color = const Color(0xFFF59E0B);
  final Paint _platePaint = Paint()..color = const Color(0xFFF8FAFC);
  final Paint _creasePaint = Paint()
    ..color = const Color(0x3DFFFFFF)
    ..strokeWidth = 1.6
    ..style = PaintingStyle.stroke;
  final Paint _streakPaint = Paint()..strokeWidth = 1.5;

  Road3DPainter({required this.engine}) : super(repaint: engine);

  void _rebuildCachesIfNeeded(Size size) {
    if (_cachedSize == size && _skylinePicture != null) return;
    _cachedSize = size;

    final w = size.width;
    final h = size.height;
    final baseHorizonY = h * 0.44;
    final baseColor = Color(engine.config.preset.colorHex);

    // Cache sky gradient
    _skyPaint.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color(0xFF1D4ED8),
        Color(0xFF38BDF8),
        Color(0xFFFDE68A),
        Color(0xFFF59E0B),
      ],
      stops: [0.0, 0.48, 0.84, 1.0],
    ).createShader(Rect.fromLTWH(0, 0, w, baseHorizonY + 40));

    // Cache player car hood & dashboard gradients
    final hoodTopY = h * 0.77;
    _hoodPaint.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color.lerp(baseColor, Colors.white, 0.35)!,
        baseColor,
        const Color(0xFF0A0F1A),
      ],
    ).createShader(Rect.fromLTWH(0, hoodTopY - 8, w, h - hoodTopY + 8));

    _dashPaint.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF1A2232), Color(0xFF080C14)],
    ).createShader(Rect.fromLTWH(0, h * 0.80, w, h * 0.20));

    // Bake skyline + lit windows once into a GPU Picture (wider than screen for parallax)
    _skylinePicture?.dispose();
    final recorder = ui.PictureRecorder();
    final c = Canvas(recorder);
    final bldgPaint = Paint()..color = const Color(0xFF1E293B);
    final winPaint = Paint()..color = const Color(0x80FEF08A);
    final cloudPaint = Paint()..color = const Color(0x66FFFFFF);

    // Sun
    final sunCenter = Offset(w * 0.72, baseHorizonY - 46);
    c.drawCircle(
      sunCenter,
      50,
      Paint()..color = const Color(0x3DFEF08A),
    );
    c.drawCircle(
      sunCenter,
      19,
      Paint()..color = const Color(0xE6FFFBEB),
    );

    // Clouds
    for (int i = 0; i < 4; i++) {
      final cx = i * w * 0.29 + 50;
      final cy = baseHorizonY * (0.24 + (i % 2) * 0.18);
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy), width: 88, height: 16),
          const Radius.circular(8),
        ),
        cloudPaint,
      );
    }

    // Pre-baked city skyline (spans -120..w+120 for smooth horizontal parallax)
    const heights = [44, 72, 34, 86, 56, 40, 92, 54, 70, 38, 80, 48, 66, 42];
    final colW = w / 12;
    for (int i = -2; i < 15; i++) {
      final bh = heights[(i + 28) % heights.length].toDouble();
      final bx = i * colW;
      c.drawRect(
        Rect.fromLTWH(bx, baseHorizonY - bh + 4, colW * 0.84, bh + 30),
        bldgPaint,
      );
      for (double wy = baseHorizonY - bh + 10; wy < baseHorizonY - 6; wy += 12) {
        for (double wx = bx + 6; wx < bx + colW * 0.70; wx += 11) {
          if (((wx.round() + wy.round() + i) % 3) != 0) {
            c.drawRect(Rect.fromLTWH(wx, wy, 3.2, 4.5), winPaint);
          }
        }
      }
    }

    _skylinePicture = recorder.endRecording();
  }

  @override
  void paint(Canvas canvas, Size size) {
    _rebuildCachesIfNeeded(size);

    final w = size.width;
    final h = size.height;
    final baseHorizonY = h * 0.44;
    final slopeShiftY = -(engine.currentSegment.slope * h * 0.11);
    final horizonY = baseHorizonY + slopeShiftY;

    final hasShake = engine.screenShake > 0.1;
    if (hasShake) {
      canvas.save();
      final shakeX = sin(engine.elapsedSeconds * 85) * engine.screenShake;
      final shakeY = cos(engine.elapsedSeconds * 72) * engine.screenShake * 0.6;
      canvas.translate(shakeX, shakeY);
    }

    // 1. Sky + Pre-baked Skyline (single drawPicture call!)
    canvas.drawRect(Rect.fromLTWH(0, 0, w, horizonY + 14), _skyPaint);
    final parallaxX =
        ((engine.playerX * 32.0) - (engine.carHeadingDeg * 1.5)).clamp(-95.0, 95.0);
    canvas.save();
    canvas.translate(parallaxX, slopeShiftY);
    canvas.drawPicture(_skylinePicture!);
    canvas.restore();

    // 2. Project 36 Road Slices (reuse pre-allocated buffer)
    double curveOffset = 0.0;
    double curveDx = 0.0;
    double hillOffset = 0.0;

    final baseWorldZ = engine.playerZ;
    final steerShift = -engine.carHeadingDeg * (w * 0.0042);

    for (int i = 0; i <= _drawSlices; i++) {
      final distMeters = 1.4 + i * _sliceStepMeters;
      final worldZ = baseWorldZ + distMeters;
      final segOffset =
          (distMeters / CarPhysicsEngine.segmentLengthMeters).floor();
      final seg = engine.segmentAtOffset(segOffset);

      curveDx += seg.curve * 0.017;
      curveOffset += curveDx;
      hillOffset += seg.slope * 1.9;

      final scale = 1.0 / (distMeters * 0.088 + 0.32);
      final halfRoadW = w * 0.70 * scale;

      final slice = _slices[i];
      slice.y =
          horizonY + (h - horizonY) * (scale * 0.96) - hillOffset * scale * 2.4;
      slice.halfRoadW = halfRoadW;
      slice.centerX = w * 0.5 -
          (engine.playerX * halfRoadW * 1.04) +
          (curveOffset * w * 0.23) +
          steerShift * (1.0 - scale * 0.42);
      slice.scale = scale;
      slice.worldZ = worldZ;
      slice.segIndex = (worldZ / 9.0).floor();
    }

    // 3. Render Ground, Sidewalks, Road, Curbs, Lanes & Roadside Props (Back-to-Front)
    final isHighway = engine.route.id == 'highway_merge';
    for (int i = _drawSlices; i >= 1; i--) {
      final far = _slices[i];
      final near = _slices[i - 1];
      if (near.y <= far.y) continue;

      final isAlt = far.segIndex.isEven;
      final farY = far.y;
      final nearY = near.y + 1.0;

      // Grass shoulder
      canvas.drawRect(
        Rect.fromLTRB(0, farY, w, nearY),
        isAlt ? _grassA : _grassB,
      );

      // Sidewalks
      final walkPaint = isAlt ? _walkA : _walkB;
      _drawTrap(
        canvas,
        far.centerX - far.halfRoadW * 1.40,
        far.centerX - far.halfRoadW * 1.06,
        farY,
        near.centerX - near.halfRoadW * 1.40,
        near.centerX - near.halfRoadW * 1.06,
        nearY,
        walkPaint,
      );
      _drawTrap(
        canvas,
        far.centerX + far.halfRoadW * 1.06,
        far.centerX + far.halfRoadW * 1.40,
        farY,
        near.centerX + near.halfRoadW * 1.06,
        near.centerX + near.halfRoadW * 1.40,
        nearY,
        walkPaint,
      );

      // Asphalt surface
      _drawTrap(
        canvas,
        far.centerX - far.halfRoadW,
        far.centerX + far.halfRoadW,
        farY,
        near.centerX - near.halfRoadW,
        near.centerX + near.halfRoadW,
        nearY,
        isAlt ? _asphaltA : _asphaltB,
      );

      // Curbs
      final curbPaint = isHighway
          ? (isAlt ? _curbRed : _curbWhite)
          : (isAlt ? _curbSlate : _curbLight);
      _drawTrap(
        canvas,
        far.centerX - far.halfRoadW * 1.07,
        far.centerX - far.halfRoadW,
        farY,
        near.centerX - near.halfRoadW * 1.07,
        near.centerX - near.halfRoadW,
        nearY,
        curbPaint,
      );
      _drawTrap(
        canvas,
        far.centerX + far.halfRoadW,
        far.centerX + far.halfRoadW * 1.07,
        farY,
        near.centerX + near.halfRoadW,
        near.centerX + near.halfRoadW * 1.07,
        nearY,
        curbPaint,
      );

      // Center Divider
      if (!isHighway) {
        final dFar = far.halfRoadW * 0.022;
        final dNear = near.halfRoadW * 0.022;
        _drawTrap(
          canvas,
          far.centerX - dFar,
          far.centerX + dFar,
          farY,
          near.centerX - dNear,
          near.centerX + dNear,
          nearY,
          _amberLine,
        );
      } else if (isAlt) {
        _drawLaneDash(canvas, far, near, 0.0, _whiteLine);
      }

      // Sub-lane dashes
      if (isAlt) {
        _drawLaneDash(canvas, far, near, -0.48, _whiteLine);
        _drawLaneDash(canvas, far, near, 0.48, _whiteLine);
      }

      // Roadside Trees, Poles & Buildings
      if (far.segIndex % 3 == 0 && i > 1) {
        _drawRoadsideProps(canvas, far, isHighway);
      }
    }

    // 4. Render AI Traffic Vehicles (Sorted Far-to-Near)
    _visibleCars.clear();
    const maxDrawZ = _drawSlices * _sliceStepMeters - 4.0;
    for (final car in engine.traffic.cars) {
      final dz = car.z - baseWorldZ;
      if (dz > 2.2 && dz < maxDrawZ) {
        _visibleCars.add(car);
      }
    }
    _visibleCars.sort((a, b) => b.z.compareTo(a.z));

    final blinkOn = (engine.signalBlinkClock * 3.0).floor().isEven;
    for (final car in _visibleCars) {
      final dz = car.z - baseWorldZ;
      final exactIdx =
          ((dz - 1.4) / _sliceStepMeters).clamp(0.0, _drawSlices - 1.0);
      final i0 = exactIdx.floor();
      final i1 = min(_drawSlices, i0 + 1);
      final t = exactIdx - i0;

      final s0 = _slices[i0];
      final s1 = _slices[i1];

      final y = s0.y + (s1.y - s0.y) * t;
      final centerX = s0.centerX + (s1.centerX - s0.centerX) * t;
      final halfRoadW = s0.halfRoadW + (s1.halfRoadW - s0.halfRoadW) * t;

      final carX = centerX + car.lateralX * halfRoadW;
      _drawTrafficCar(canvas, car, carX, y, halfRoadW, blinkOn);
    }

    // 5. High-Speed Motion Wind Streaks (>72 km/h)
    if (engine.speedKmh.abs() > 72) {
      final alpha = ((engine.speedKmh.abs() - 72) / 90).clamp(0.0, 0.30);
      _streakPaint.color = Colors.white.withValues(alpha: alpha);
      for (int s = 0; s < 8; s++) {
        final angle = (s / 8.0) * 2 * pi + (engine.elapsedSeconds * 0.4);
        final r1 = w * 0.36;
        final r2 = w * 0.56;
        canvas.drawLine(
          Offset(w * 0.5 + cos(angle) * r1, horizonY + sin(angle) * r1 * 0.5),
          Offset(w * 0.5 + cos(angle) * r2, horizonY + sin(angle) * r2 * 0.5),
          _streakPaint,
        );
      }
    }

    // 6. Player Car Hood & Sculpted Dashboard Shelf
    _drawPlayerHood(canvas, w, h);

    // 7. Red Crash Impact Flash (fast border overlay, zero RadialGradient allocation)
    if (engine.crashFlashAlpha > 0.01) {
      _flashPaint.color = const Color(0xFFEF4444)
          .withValues(alpha: engine.crashFlashAlpha * 0.32);
      canvas.drawRect(Rect.fromLTWH(0, 0, w, h), _flashPaint);
    }

    if (hasShake) {
      canvas.restore();
    }
  }

  void _drawRoadsideProps(Canvas canvas, _ProjectedSlice slice, bool isHighway) {
    final poleHeight = slice.halfRoadW * 0.48;
    final leftX = slice.centerX - slice.halfRoadW * 1.14;
    final rightX = slice.centerX + slice.halfRoadW * 1.14;

    _polePaint.strokeWidth = (2.4 * slice.scale).clamp(0.8, 3.4);
    canvas.drawLine(
        Offset(leftX, slice.y), Offset(leftX, slice.y - poleHeight), _polePaint);
    canvas.drawLine(Offset(rightX, slice.y),
        Offset(rightX, slice.y - poleHeight), _polePaint);

    if (slice.scale > 0.14) {
      if (slice.segIndex % 6 == 0 || isHighway) {
        _drawTree(
            canvas, leftX - slice.halfRoadW * 0.25, slice.y, slice.halfRoadW);
        _drawTree(
            canvas, rightX + slice.halfRoadW * 0.25, slice.y, slice.halfRoadW);
      } else {
        final bWidth = slice.halfRoadW * 0.60;
        final bHeight = slice.halfRoadW * (0.72 + (slice.segIndex % 3) * 0.22);
        final facade = slice.segIndex.isEven ? _bldgA : _bldgB;

        final lLeft = leftX - bWidth - slice.halfRoadW * 0.18;
        final rLeft = rightX + slice.halfRoadW * 0.18;
        canvas.drawRect(
            Rect.fromLTWH(lLeft, slice.y - bHeight, bWidth, bHeight), facade);
        canvas.drawRect(
            Rect.fromLTWH(rLeft, slice.y - bHeight, bWidth, bHeight), facade);

        if (bHeight > 22) {
          canvas.drawRect(
            Rect.fromLTWH(
                lLeft + 4, slice.y - bHeight * 0.72, bWidth - 8, bHeight * 0.14),
            _bldgGlass,
          );
          canvas.drawRect(
            Rect.fromLTWH(
                rLeft + 4, slice.y - bHeight * 0.72, bWidth - 8, bHeight * 0.14),
            _bldgGlass,
          );
        }
      }
    }
  }

  void _drawTree(Canvas canvas, double x, double baseY, double halfRoadW) {
    final trunkH = halfRoadW * 0.25;
    final trunkW = (halfRoadW * 0.06).clamp(2.0, 11.0);
    canvas.drawRect(
      Rect.fromLTWH(x - trunkW / 2, baseY - trunkH, trunkW, trunkH),
      _trunkPaint,
    );
    final crownR = (halfRoadW * 0.19).clamp(4.0, 38.0);
    canvas.drawCircle(
        Offset(x, baseY - trunkH - crownR * 0.55), crownR, _crownDark);
    canvas.drawCircle(Offset(x - crownR * 0.22, baseY - trunkH - crownR * 0.72),
        crownR * 0.62, _crownLight);
  }

  void _drawTrafficCar(
    Canvas canvas,
    TrafficCar car,
    double cx,
    double baseY,
    double halfRoadW,
    bool blinkOn,
  ) {
    final carW = halfRoadW * car.type.widthRatio * 2.1;
    final carH = carW * car.type.heightRatio;
    if (carW < 5.0) return;

    final left = cx - carW * 0.5;
    final top = baseY - carH;

    // Ground shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, baseY + carH * 0.03),
        width: carW * 1.12,
        height: carH * 0.18,
      ),
      _shadowPaint,
    );

    // Tires
    final tireW = carW * 0.18;
    final tireH = carH * 0.24;
    canvas.drawRect(
        Rect.fromLTWH(left + carW * 0.05, baseY - tireH, tireW, tireH),
        _tirePaint);
    canvas.drawRect(
        Rect.fromLTWH(left + carW * 0.77, baseY - tireH, tireW, tireH),
        _tirePaint);

    // Lower body chassis (zero per-car shader allocation!)
    _carBodyPaint.color = car.bodyColor;
    final lowerH = carH * 0.54;
    final lowerTop = baseY - lowerH - carH * 0.10;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left, lowerTop, carW, lowerH),
        Radius.circular(carW * 0.11),
      ),
      _carBodyPaint,
    );

    // Subtle specular highlight strip across hood/trunk
    _carHighlightPaint.color = const Color(0x38FFFFFF);
    canvas.drawRect(
      Rect.fromLTWH(left + carW * 0.08, lowerTop + 2, carW * 0.84, lowerH * 0.16),
      _carHighlightPaint,
    );

    // Upper cabin trapezoid (reuses _path)
    final roofInset =
        car.type == TrafficVehicleType.truck ? carW * 0.04 : carW * 0.14;
    _path
      ..reset()
      ..moveTo(left + roofInset, top)
      ..lineTo(left + carW - roofInset, top)
      ..lineTo(left + carW * 0.94, lowerTop + carH * 0.04)
      ..lineTo(left + carW * 0.06, lowerTop + carH * 0.04)
      ..close();
    canvas.drawPath(_path, _carBodyPaint);

    // Windshield / Rear glass
    final glassInset = roofInset + carW * 0.05;
    _path
      ..reset()
      ..moveTo(left + glassInset, top + carH * 0.08)
      ..lineTo(left + carW - glassInset, top + carH * 0.08)
      ..lineTo(left + carW * 0.87, lowerTop)
      ..lineTo(left + carW * 0.13, lowerTop)
      ..close();
    canvas.drawPath(_path, _carGlassPaint);

    // Taxi roof sign
    if (car.type == TrafficVehicleType.taxi && carW > 18) {
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(cx, top - carH * 0.04),
          width: carW * 0.25,
          height: carH * 0.11,
        ),
        _taxiSignPaint,
      );
    }

    // Headlights vs Taillights
    final lightY = lowerTop + lowerH * 0.34;
    final lightW = carW * 0.19;
    final lightH = carH * 0.14;
    final lRect = Rect.fromLTWH(left + carW * 0.07, lightY, lightW, lightH);
    final rRect = Rect.fromLTWH(left + carW * 0.74, lightY, lightW, lightH);

    if (car.isOncoming) {
      canvas.drawCircle(lRect.center, lightW * 0.95, _headGlowPaint);
      canvas.drawCircle(rRect.center, lightW * 0.95, _headGlowPaint);
      canvas.drawRect(lRect, _headlightPaint);
      canvas.drawRect(rRect, _headlightPaint);
    } else {
      if (car.isBraking) {
        canvas.drawCircle(lRect.center, lightW * 1.0, _brakeGlowPaint);
        canvas.drawCircle(rRect.center, lightW * 1.0, _brakeGlowPaint);
      }
      final tPaint = car.isBraking ? _brakePaint : _tailPaint;
      canvas.drawRect(lRect, tPaint);
      canvas.drawRect(rRect, tPaint);

      if (car.turnSignal != 0 && blinkOn) {
        final sigRect = car.turnSignal < 0
            ? Rect.fromLTWH(left + carW * 0.02, lightY, lightW * 0.45, lightH)
            : Rect.fromLTWH(left + carW * 0.91, lightY, lightW * 0.45, lightH);
        canvas.drawRect(sigRect, _signalPaint);
      }
    }

    if (carW > 22) {
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(cx, lowerTop + lowerH * 0.65),
          width: carW * 0.24,
          height: carH * 0.10,
        ),
        _platePaint,
      );
    }
  }

  void _drawPlayerHood(Canvas canvas, double w, double h) {
    final hoodShift = engine.carHeadingDeg * 1.5;
    final hoodTopY = h * 0.77;

    _path
      ..reset()
      ..moveTo(w * 0.12 + hoodShift, h)
      ..quadraticBezierTo(
          w * 0.22 + hoodShift, hoodTopY, w * 0.5 + hoodShift, hoodTopY - 6)
      ..quadraticBezierTo(
          w * 0.78 + hoodShift, hoodTopY, w * 0.88 + hoodShift, h)
      ..close();
    canvas.drawPath(_path, _hoodPaint);

    canvas.drawLine(
      Offset(w * 0.30 + hoodShift, hoodTopY + 4),
      Offset(w * 0.24 + hoodShift, h),
      _creasePaint,
    );
    canvas.drawLine(
      Offset(w * 0.70 + hoodShift, hoodTopY + 4),
      Offset(w * 0.76 + hoodShift, h),
      _creasePaint,
    );

    _path
      ..reset()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.88)
      ..quadraticBezierTo(w * 0.5, h * 0.81, w, h * 0.88)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(_path, _dashPaint);
  }

  void _drawLaneDash(
    Canvas canvas,
    _ProjectedSlice far,
    _ProjectedSlice near,
    double normalizedOffset,
    Paint paint,
  ) {
    final fx = far.centerX + far.halfRoadW * normalizedOffset;
    final nx = near.centerX + near.halfRoadW * normalizedOffset;
    final fw = (far.halfRoadW * 0.016).clamp(0.8, 5.5);
    final nw = (near.halfRoadW * 0.016).clamp(1.0, 7.5);
    _drawTrap(canvas, fx - fw, fx + fw, far.y, nx - nw, nx + nw, near.y + 1.0,
        paint);
  }

  void _drawTrap(
    Canvas canvas,
    double x1,
    double x2,
    double y1,
    double x3,
    double x4,
    double y2,
    Paint paint,
  ) {
    _path
      ..reset()
      ..moveTo(x1, y1)
      ..lineTo(x2, y1)
      ..lineTo(x4, y2)
      ..lineTo(x3, y2)
      ..close();
    canvas.drawPath(_path, paint);
  }

  @override
  bool shouldRepaint(covariant Road3DPainter oldDelegate) => false;
}