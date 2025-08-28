// lib/services/daily_reward_service.dart
import 'package:shared_preferences/shared_preferences.dart';

class DailyRewardService {
  DailyRewardService._();
  static final I = DailyRewardService._();

  static const _kPref = 'last_daily_reward_ymd';

  String _ymd(DateTime dt) => '${dt.year}-${dt.month}-${dt.day}';

  Future<bool> canClaim() async {
    final p = await SharedPreferences.getInstance();
    final last = p.getString(_kPref);
    return last != _ymd(DateTime.now());
  }

  Future<void> markClaimed() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kPref, _ymd(DateTime.now()));
  }
}
