import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../models/crash_record.dart';
import '../models/drive_session_result.dart';
import '../widgets/damage_hud_widget.dart';

class EvaluationScreen extends StatefulWidget {
  final List<DriveSessionResult> results;
  final VoidCallback onBackToLessons;
  final ValueChanged<String> onRetryRoute;

  const EvaluationScreen({
    super.key,
    required this.results,
    required this.onBackToLessons,
    required this.onRetryRoute,
  });

  @override
  State<EvaluationScreen> createState() => _EvaluationScreenState();
}

class _EvaluationScreenState extends State<EvaluationScreen> {
  int _selectedIndex = 0;

  @override
  void didUpdateWidget(covariant EvaluationScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.results.length != oldWidget.results.length) {
      _selectedIndex = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.results.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.analytics_outlined,
                size: 56,
                color: AppTheme.textMuted,
              ),
              const SizedBox(height: 12),
              const Text(
                'No Drive Evaluations Yet',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Complete any lesson or Free Drive session to view your driving score and crash telemetry report.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: widget.onBackToLessons,
                child: const Text('Start a Drive'),
              ),
            ],
          ),
        ),
      );
    }

    final active =
        widget.results[_selectedIndex.clamp(0, widget.results.length - 1)];

    // Rebuild 8-side damage map from this session's crash records
    final Map<CrashSide, double> sideDamageMap = {
      for (final s in CrashSide.values) s: 0.0,
    };
    for (final c in active.crashes) {
      sideDamageMap[c.side] =
          ((sideDamageMap[c.side] ?? 0.0) + c.damageAmount / 45.0)
              .clamp(0.0, 1.0);
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Header Row
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: widget.onBackToLessons,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.textPrimary,
                side: const BorderSide(color: AppTheme.border),
              ),
              icon: const Icon(Icons.arrow_back_rounded, size: 15),
              label: const Text('Lessons'),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Drive Evaluation',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  Text(
                    '${active.routeTitle} • ${active.stageLabel}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            ElevatedButton(
              onPressed: () => widget.onRetryRoute(active.routeId),
              child: const Text('Retry Drive'),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Past Sessions Selector (if > 1)
        if (widget.results.length > 1) ...[
          SizedBox(
            height: 34,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: widget.results.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                final r = widget.results[idx];
                final sel = idx == _selectedIndex;
                return GestureDetector(
                  onTap: () => setState(() => _selectedIndex = idx),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: sel
                          ? AppTheme.accentBlue.withValues(alpha: 0.2)
                          : AppTheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: sel ? AppTheme.accentBlue : AppTheme.border,
                      ),
                    ),
                    child: Text(
                      '${r.routeTitle} (${r.totalScore})',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: sel
                            ? AppTheme.accentBlue
                            : AppTheme.textSecondary,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Primary Score Card (Matches GearZero 92/100 Card)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.border),
          ),
          child: Wrap(
            spacing: 16,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: (active.passed
                              ? AppTheme.emerald
                              : AppTheme.dangerRed)
                          .withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      active.passed
                          ? 'PASSED • ${active.stars}/5 STARS'
                          : 'NEEDS PRACTICE • ${active.stars}/5 STARS',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: active.passed
                            ? AppTheme.emerald
                            : AppTheme.dangerRed,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${active.totalScore} / 100',
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  Text(
                    '${active.distanceMeters.round()}m driven • ${active.crashes.length} registered crash(es)',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
              _metricBox('ELAPSED TIME', active.formattedTime, AppTheme.textPrimary),
              _metricBox(
                'ENGINE STALLS',
                '${active.engineStalls}',
                active.engineStalls == 0 ? AppTheme.emerald : AppTheme.amber,
              ),
              _metricBox('GEAR SHIFTS', '${active.gearShifts}', AppTheme.accentBlue),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 4 Category Breakdown Cards
        GridView.count(
          crossAxisCount: MediaQuery.of(context).size.width > 640 ? 4 : 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 1.55,
          children: [
            _breakdownCard('Gear Shifting', active.gearShiftingScore),
            _breakdownCard('Clutch Control', active.clutchControlScore),
            _breakdownCard('Braking & Lever', active.brakingScore),
            _breakdownCard('Lane & Safety', active.laneSafetyScore),
          ],
        ),
        const SizedBox(height: 14),

        // Instructor Tip Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.accentBlue.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppTheme.accentBlue.withValues(alpha: 0.4),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.lightbulb_outline_rounded,
                color: AppTheme.accentBlue,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Instructor Feedback',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      active.instructorTip,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Crash Registry & 8-Side Impact Report
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Registered Crash & Damage Report',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Logs exact impact side, object hit, speed, and road/GPS location',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  DamageHudWidget(
                    sideDamage: sideDamageMap,
                    totalDamagePercent: active.totalDamagePercent,
                    width: 48,
                    height: 80,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (active.crashes.isEmpty)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.emerald.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.verified_rounded,
                          color: AppTheme.emerald, size: 18),
                      SizedBox(width: 8),
                      Text(
                        'Zero crashes recorded — spotless vehicle body!',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.emerald,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...active.crashes.asMap().entries.map((entry) {
                  final idx = entry.key + 1;
                  final c = entry.value;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceElevated,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppTheme.dangerRed.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 13,
                          backgroundColor:
                              AppTheme.dangerRed.withValues(alpha: 0.22),
                          child: Text(
                            '#$idx',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.dangerRed,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${c.side.label} • Hit ${c.objectType.label}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Location: ${c.formattedLocation}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Impact Speed: ${c.impactSpeedKmh.round()} km/h • Damage: +${c.damageAmount.round()}%',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.amber,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
      ],
    );
  }

  Widget _metricBox(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.textMuted,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _breakdownCard(String title, int score) {
    final color = score >= 85
        ? AppTheme.emerald
        : (score >= 65 ? AppTheme.amber : AppTheme.dangerRed);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              Text(
                '$score%',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                  color: color,
                ),
              ),
            ],
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: score / 100.0,
              minHeight: 6,
              backgroundColor: AppTheme.border,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ],
      ),
    );
  }
}