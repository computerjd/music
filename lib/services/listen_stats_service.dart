import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ListenStatsService {
  ListenStatsService._();
  static final ListenStatsService instance = ListenStatsService._();
  static const _totalSecondsKey = 'listen_total_seconds';

  final ValueNotifier<int> totalSeconds = ValueNotifier<int>(0);

  Future<void> init() async {
    try {
      final sp = await SharedPreferences.getInstance();
      totalSeconds.value = sp.getInt(_totalSecondsKey) ?? 0;
    } catch (_) {}
  }

  Future<void> addSeconds(int sec) async {
    if (sec <= 0) return;
    totalSeconds.value = totalSeconds.value + sec;
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setInt(_totalSecondsKey, totalSeconds.value);
    } catch (_) {}
  }
}
