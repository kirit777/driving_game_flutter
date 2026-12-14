import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import '../core/theme/app_theme.dart';
import '../models/car_config.dart';
import '../models/drive_session_result.dart';
import '../models/lesson_route.dart';
import '../services/location_road_service.dart';
import '../services/storage_service.dart';
import 'cockpit_screen.dart';
import 'evaluation_screen.dart';
import 'garage_screen.dart';
import 'lessons_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final StorageService _storage = StorageService();
  final LocationRoadService _locationService = LocationRoadService();

  int _selectedTab = 0; // 0 = Lessons, 1 = Garage, 2 = Results
  CarConfig _carConfig = const CarConfig();
  List<DriveSessionResult> _results = [];
  bool _loadingGps = false;

  @override
  void initState() {
    super.initState();
    _loadSavedData();
  }

  Future<void> _loadSavedData() async {
    final cfg = await _storage.loadCarConfig();
    final res = await _storage.loadResults();
    if (!mounted) return;
    setState(() {
      _carConfig = cfg;
      _results = res;
    });
  }

  Future<void> _updateCarConfig(CarConfig next) async {
    setState(() => _carConfig = next);
    await _storage.saveCarConfig(next);
  }

  Future<void> _launchRoute(
    LessonRoute route, {
    List<LatLng> mapPolyline = const [],
  }) async {
    final result = await Navigator.of(context).push<DriveSessionResult>(
      MaterialPageRoute(
        builder: (_) => CockpitScreen(
          route: route,
          carConfig: _carConfig,
          mapPolyline: mapPolyline,
        ),
      ),
    );

    if (result != null && mounted) {
      await _storage.saveResult(result);
      final refreshed = await _storage.loadResults();
      if (!mounted) return;
      setState(() {
        _results = refreshed;
        _selectedTab = 2;
      });
    }
  }

  Future<void> _launchLiveGpsFreeDrive() async {
    if (_loadingGps) return;
    setState(() => _loadingGps = true);

    try {
      final bundle = await _locationService.loadNearbyFreeDriveRoads();
      if (!mounted) return;

      final freeRoute = LessonRoute(
        id: 'gps_free_drive',
        title: 'Free Drive • ${bundle.areaTitle}',
        stageLabel: bundle.isLiveOsmData
            ? 'Live OSM Map Road • GPS'
            : 'GPS Area Free Drive',
        description:
            'Open road synced to your current location. Drive freely with real traffic and crash logging.',
        targetLabel: 'Endless • Live Location',
        targetDistanceMeters: 999999,
        speedLimitKmh: bundle.segments.isNotEmpty
            ? bundle.segments.first.speedLimitKmh
            : 50,
        trafficDensity: 0.60,
        isFreeDrive: true,
        customSegments: bundle.segments,
      );

      setState(() => _loadingGps = false);
      await _launchRoute(freeRoute, mapPolyline: bundle.polylinePoints);
    } catch (_) {
      if (mounted) {
        setState(() => _loadingGps = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(),
            Expanded(
              child: IndexedStack(
                index: _selectedTab,
                children: [
                  LessonsScreen(
                    results: _results,
                    loadingGps: _loadingGps,
                    onLaunchRoute: _launchRoute,
                    onLaunchFreeDrive: _launchLiveGpsFreeDrive,
                    onOpenGarage: () => setState(() => _selectedTab = 1),
                  ),
                  GarageScreen(
                    config: _carConfig,
                    onChanged: _updateCarConfig,
                  ),
                  EvaluationScreen(
                    results: _results,
                    onBackToLessons: () => setState(() => _selectedTab = 0),
                    onRetryRoute: (routeId) {
                      if (routeId == 'gps_free_drive') {
                        _launchLiveGpsFreeDrive();
                      } else {
                        final r = LessonRoute.builtInLessons.firstWhere(
                          (e) => e.id == routeId,
                          orElse: () => LessonRoute.builtInLessons.first,
                        );
                        _launchRoute(r);
                      }
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        border: Border(bottom: BorderSide(color: AppTheme.border)),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: AppTheme.accentBlue.withValues(alpha: 0.18),
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.accentBlue),
            ),
            child: const Icon(
              Icons.speed_rounded,
              size: 17,
              color: AppTheme.accentBlue,
            ),
          ),
          const SizedBox(width: 8),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'GearZero',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              Text(
                'Manual Driving Academy',
                style: TextStyle(fontSize: 9.5, color: AppTheme.textMuted),
              ),
            ],
          ),
          const Spacer(),
          _navPill(0, Icons.map_rounded, 'Lessons'),
          const SizedBox(width: 6),
          _navPill(1, Icons.directions_car_rounded, 'Garage'),
          const SizedBox(width: 6),
          _navPill(2, Icons.analytics_rounded, 'Results'),
        ],
      ),
    );
  }

  Widget _navPill(int index, IconData icon, String label) {
    final active = _selectedTab == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedTab = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active ? AppTheme.accentBlue : AppTheme.surfaceElevated,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: active ? AppTheme.accentBlue : AppTheme.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13,
              color: active ? const Color(0xFF070C15) : AppTheme.textSecondary,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: active ? const Color(0xFF070C15) : AppTheme.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}