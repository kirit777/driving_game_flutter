import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../models/drive_session_result.dart';
import '../models/lesson_route.dart';

class LessonsScreen extends StatelessWidget {
  final List<DriveSessionResult> results;
  final bool loadingGps;
  final ValueChanged<LessonRoute> onLaunchRoute;
  final VoidCallback onLaunchFreeDrive;
  final VoidCallback onOpenGarage;

  const LessonsScreen({
    super.key,
    required this.results,
    required this.loadingGps,
    required this.onLaunchRoute,
    required this.onLaunchFreeDrive,
    required this.onOpenGarage,
  });

  DriveSessionResult? _bestFor(String routeId) {
    final matching = results.where((r) => r.routeId == routeId).toList();
    if (matching.isEmpty) return null;
    matching.sort((a, b) => b.totalScore.compareTo(a.totalScore));
    return matching.first;
  }

  @override
  Widget build(BuildContext context) {
    final featured = LessonRoute.builtInLessons.first;
    final practiceModules = LessonRoute.builtInLessons.skip(1).toList();
    final completedCount = LessonRoute.builtInLessons
        .where((l) => _bestFor(l.id)?.passed == true)
        .length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Featured Hero Lesson (Downtown Gridlock & Shifting)
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF142138), Color(0xFF0E1626)],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppTheme.accentBlue.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'NEXT UP • 5-SPEED H-GATE • RHD',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: AppTheme.accentBlue,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (_bestFor(featured.id) != null)
                    Text(
                      'Best: ${_bestFor(featured.id)!.totalScore}/100',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.emerald,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                featured.title,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                featured.description,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => onLaunchRoute(featured),
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: const Text('Launch Cockpit'),
                  ),
                  OutlinedButton.icon(
                    onPressed: onOpenGarage,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.textPrimary,
                      side: const BorderSide(color: AppTheme.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    icon: const Icon(Icons.tune_rounded, size: 16),
                    label: const Text('Configure Car'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Live GPS Free Drive Card (OpenStreetMap Real Roads)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0E2A26), Color(0xFF101C2E)],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppTheme.emerald.withValues(alpha: 0.55),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppTheme.emerald.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.my_location_rounded,
                  color: AppTheme.emerald,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Free Driving Mode (Live GPS Map)',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Generates real curves, speed limits & live mini-map from nearby OpenStreetMap roads at your location.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton(
                onPressed: loadingGps ? null : onLaunchFreeDrive,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.emerald,
                  foregroundColor: const Color(0xFF05130E),
                ),
                child: loadingGps
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xFF05130E),
                        ),
                      )
                    : const Text('Free Drive'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),

        // Practice Modules Header
        Row(
          children: [
            const Text(
              'Practice Modules',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
              ),
            ),
            const Spacer(),
            Text(
              '$completedCount OF ${LessonRoute.builtInLessons.length} COMPLETED',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppTheme.textMuted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Responsive Module Cards
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth > 700 ? 3 : 1;
            if (cols == 1) {
              return Column(
                children: practiceModules
                    .map((m) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _ModuleCard(
                            route: m,
                            best: _bestFor(m.id),
                            onTap: () => onLaunchRoute(m),
                          ),
                        ))
                    .toList(),
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: practiceModules
                  .map(
                    (m) => Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: _ModuleCard(
                          route: m,
                          best: _bestFor(m.id),
                          onTap: () => onLaunchRoute(m),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            );
          },
        ),
      ],
    );
  }
}

class _ModuleCard extends StatelessWidget {
  final LessonRoute route;
  final DriveSessionResult? best;
  final VoidCallback onTap;

  const _ModuleCard({
    required this.route,
    required this.best,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final badgeColor = route.isHillStage
        ? AppTheme.amber
        : (route.isReverseStage ? AppTheme.accentBlue : AppTheme.emerald);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 70,
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  badgeColor.withValues(alpha: 0.22),
                  const Color(0xFF0D1422),
                ],
              ),
            ),
            child: Row(
              children: [
                Icon(
                  route.isHillStage
                      ? Icons.terrain_rounded
                      : (route.isReverseStage
                          ? Icons.u_turn_left_rounded
                          : Icons.add_road_rounded),
                  size: 32,
                  color: badgeColor,
                ),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppTheme.bgDark.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    route.stageLabel,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: badgeColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            route.title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            route.description,
            style: const TextStyle(
              fontSize: 12,
              height: 1.35,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  best != null
                      ? 'Best: ${best!.totalScore}/100 • ${best!.formattedTime}'
                      : route.targetLabel,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppTheme.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              ElevatedButton(
                onPressed: onTap,
                style: ElevatedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  minimumSize: const Size(0, 32),
                ),
                child: Text(best != null ? 'Practice' : 'Start'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}