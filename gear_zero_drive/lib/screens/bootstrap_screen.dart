import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../services/audio_cache_service.dart';
import 'home_shell.dart';

class BootstrapScreen extends StatefulWidget {
  const BootstrapScreen({super.key});

  @override
  State<BootstrapScreen> createState() => _BootstrapScreenState();
}

class _BootstrapScreenState extends State<BootstrapScreen> {
  final AudioCacheService _audio = AudioCacheService();

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    try {
      await _audio
          .initializeAndCacheSounds()
          .timeout(const Duration(seconds: 8));
    } catch (_) {
      // Proceed even if audio initialization fails on an unsupported host
    }
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const HomeShell()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      body: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 360),
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppTheme.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: AppTheme.accentBlue.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                  border: Border.all(color: AppTheme.accentBlue, width: 2),
                ),
                child: const Icon(
                  Icons.directions_car_filled_rounded,
                  size: 32,
                  color: AppTheme.accentBlue,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'GearZero Drive',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Manual Driving Academy & Live GPS Free Drive',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 24),
              ValueListenableBuilder<double>(
                valueListenable: _audio.downloadProgress,
                builder: (_, progress, __) {
                  return Column(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 7,
                          backgroundColor: AppTheme.border,
                          valueColor: const AlwaysStoppedAnimation(
                            AppTheme.accentBlue,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      ValueListenableBuilder<String>(
                        valueListenable: _audio.statusMessage,
                        builder: (_, msg, __) => Text(
                          '$msg (${(progress * 100).round()}%)',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}