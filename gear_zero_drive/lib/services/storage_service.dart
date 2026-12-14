import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/car_config.dart';
import '../models/drive_session_result.dart';

class StorageService {
  static const String _carConfigKey = 'gearzero_car_config_v1';
  static const String _resultsKey = 'gearzero_drive_results_v1';

  Future<CarConfig> loadCarConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_carConfigKey);
    if (raw == null) return const CarConfig();
    try {
      return CarConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const CarConfig();
    }
  }

  Future<void> saveCarConfig(CarConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_carConfigKey, jsonEncode(config.toJson()));
  }

  Future<List<DriveSessionResult>> loadResults() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_resultsKey);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      final results = <DriveSessionResult>[];
      for (final item in list) {
        if (item is Map) {
          results.add(
            DriveSessionResult.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
      return results;
    } catch (_) {
      return [];
    }
  }

  Future<void> saveResult(DriveSessionResult result) async {
    final existing = await loadResults();
    final updated = [result, ...existing].take(30).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _resultsKey,
      jsonEncode(updated.map((r) => r.toJson()).toList()),
    );
  }
}