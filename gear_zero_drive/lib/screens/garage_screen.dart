import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../models/car_config.dart';

class GarageScreen extends StatelessWidget {
  final CarConfig config;
  final ValueChanged<CarConfig> onChanged;

  const GarageScreen({
    super.key,
    required this.config,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final preset = config.preset;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Car Preview & Selector Card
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
                  Text(
                    preset.name,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    preset.engineSpec,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.accentBlue,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Car Switcher Chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: CarPreset.presets.map((car) {
                    final active = car.id == config.carId;
                    return GestureDetector(
                      onTap: () => onChanged(config.copyWith(carId: car.id)),
                      child: Container(
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? Color(car.colorHex).withValues(alpha: 0.28)
                              : AppTheme.surfaceElevated,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: active
                                ? Color(car.colorHex)
                                : AppTheme.border,
                            width: active ? 1.8 : 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.directions_car_filled_rounded,
                              size: 16,
                              color: Color(car.colorHex),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              car.name,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  _specTile(
                    'TRANSMISSION',
                    config.gearboxType.isAuto
                        ? 'Automatic'
                        : '${config.gearboxType.maxForwardGears}-Speed + R',
                  ),
                  _specTile(
                    'POWER / GRIP',
                    '${(preset.maxPowerFactor * 100).round()}% / ${(preset.gripFactor * 100).round()}%',
                  ),
                  _specTile(
                    'STEERING',
                    config.rightHandDrive ? 'Right-Hand' : 'Left-Hand',
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Cockpit & Gearbox Setup Card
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
              const Text(
                'Cockpit & Gearbox Setup',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Gearbox Pattern',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: GearboxType.values.map((gb) {
                  final selected = config.gearboxType == gb;
                  return GestureDetector(
                    onTap: () => onChanged(config.copyWith(gearboxType: gb)),
                    child: Container(
                      width: 170,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: selected
                            ? AppTheme.accentBlue.withValues(alpha: 0.16)
                            : AppTheme.surfaceElevated,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: selected ? AppTheme.accentBlue : AppTheme.border,
                          width: selected ? 1.8 : 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            gb.title,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: selected
                                  ? AppTheme.accentBlue
                                  : AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            gb.subtitle,
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 18),

              // Clutch Realism Pills
              const Text(
                'Clutch Realism',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: ClutchRealism.values.map((mode) {
                  final selected = config.clutchRealism == mode;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () =>
                          onChanged(config.copyWith(clutchRealism: mode)),
                      child: Container(
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: selected
                              ? AppTheme.accentBlue
                              : AppTheme.surfaceElevated,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: selected
                                ? AppTheme.accentBlue
                                : AppTheme.border,
                          ),
                        ),
                        child: Text(
                          mode.label,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: selected
                                ? const Color(0xFF070C15)
                                : AppTheme.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 18),

              // Steering Wheel Sensitivity Slider
              _sliderRow(
                title: 'Steering Wheel Sensitivity',
                valueText: '${(config.steeringSensitivity * 100).round()}%',
                value: config.steeringSensitivity,
                min: 0.30,
                max: 1.00,
                onChanged: (v) =>
                    onChanged(config.copyWith(steeringSensitivity: v)),
              ),
              const SizedBox(height: 10),

              // Clutch Bite Zone Width Slider
              _sliderRow(
                title: 'Clutch Bite Zone Width',
                valueText: '${(config.clutchBiteWidth * 100).round()}%',
                value: config.clutchBiteWidth,
                min: 0.20,
                max: 0.80,
                onChanged: (v) =>
                    onChanged(config.copyWith(clutchBiteWidth: v)),
              ),
              const SizedBox(height: 8),

              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Right-Hand Drive Cockpit (RHD)',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Place steering wheel on right side of cockpit',
                  style: TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                ),
                activeThumbColor: AppTheme.accentBlue,
                value: config.rightHandDrive,
                onChanged: (v) =>
                    onChanged(config.copyWith(rightHandDrive: v)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _specTile(String label, String value) {
    return Expanded(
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
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sliderRow({
    required String title,
    required String valueText,
    required double value,
    required double min,
    required double max,
    required ValueChanged<double> onChanged,
  }) {
    return Column(
      children: [
        Row(
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
            const Spacer(),
            Text(
              valueText,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppTheme.accentBlue,
              ),
            ),
          ],
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          onChanged: onChanged,
        ),
      ],
    );
  }
}