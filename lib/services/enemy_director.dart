import 'dart:math';

import 'package:flutter_project/data/enemy_counter.dart';
import 'package:flutter_project/data/game_data.dart';
import 'package:flutter_project/actors/enemy.dart';
import 'package:flutter_project/actors/player.dart';

/// Config structs
class SpawnRule {
  const SpawnRule({
    required this.cadence,
    required this.lifetime,
    required this.penaltyPts,
    required this.difficulty,
    this.windowStartMinute, // minutes from midnight (for Daily)
    this.windowEndMinute,   // minutes from midnight (for Daily)
  });

  final SpawnCadence cadence;
  final Duration lifetime;
  final int penaltyPts;
  final EnemyDifficulty difficulty;

  /// Only used for Daily: [windowStartMinute, windowEndMinute] inclusive of start, exclusive of end.
  final int? windowStartMinute;
  final int? windowEndMinute;
}

class EnemyDirector {
  EnemyDirector._();
  static final EnemyDirector I = EnemyDirector._();

  /// Last time we processed; persisted by the app via GameData.lastEnemyTickIso
  DateTime? lastTick;

  /// Tweakable defaults.
  ///
  /// - Daily: window 12:00–18:00, lifetime 24h, penalty 15
  /// - Weekly: Monday 06:00, lifetime 7d, penalty 50
  /// - Monthly: 1st 00:00, lifetime 30d, penalty 100
  SpawnRule daily = const SpawnRule(
    cadence: SpawnCadence.daily,
    lifetime: Duration(hours: 24),
    penaltyPts: 15,
    difficulty: EnemyDifficulty.normal,
    windowStartMinute: 12 * 60,
    windowEndMinute: 18 * 60,
  );

  SpawnRule weekly = const SpawnRule(
    cadence: SpawnCadence.weekly,
    lifetime: Duration(days: 7),
    penaltyPts: 50,
    difficulty: EnemyDifficulty.normal,
  );

  SpawnRule monthly = const SpawnRule(
    cadence: SpawnCadence.monthly,
    lifetime: Duration(days: 30),
    penaltyPts: 100,
    difficulty: EnemyDifficulty.hard,
  );

  /// Deterministic “random” in [0,1) from an arbitrary string seed.
  /// FNV-1a 32-bit hash → double.
  double _seededUnit(String seed) {
    int h = 0x811C9DC5;
    for (final code in seed.codeUnits) {
      h ^= code;
      h = (h * 0x01000193) & 0xFFFFFFFF;
    }
    // Keep 24 bits for mantissa-ish
    final v = (h & 0x00FFFFFF) / 0x01000000; // [0,1)
    return v;
  }

  /// Main tick: generate spawns between [lastTick, now], apply penalties+expiry,
  /// and return the new list. This is **pure**, no side effects other than updating [lastTick].
  Future<List<EnemyEncounter>> tickGame({
    required GameData game,
    required List<EnemyEncounter> existing,
    DateTime? nowOverride,
  }) async {
    final now = nowOverride ?? DateTime.now();
    DateTime start = lastTick ?? now;

    // If lastTick is null, back up to the beginning of the current day so we
    // generate today's deterministic spawns on first run.
    if (lastTick == null) {
      start = DateTime(now.year, now.month, now.day);
    }

    // --- 1) Start from current existing and remove expired while applying penalties
    final List<EnemyEncounter> out = [];
    for (final e in existing) {
      if (e.defeated) {
        out.add(e);
        continue;
      }
      final lifetime = _lifetimeFor(e.cadence);
      final expireAt = e.dueAt.add(lifetime);
      if (now.isBefore(expireAt)) {
        // Still active
        out.add(e);
      } else {
        // Expired → apply penalty if not applied yet, then drop
        if (!e.appliedPenalty) {
          _applyPenalty(game.player, e.penaltyPts);
          e.appliedPenalty = true;
        }
        // do not re-add (disappears)
      }
    }

    // --- 2) Generate spawns deterministically over the [start, now] window
    // We’ll walk days/weeks/months buckets that intersect the window.

    // Daily: for each day D in [start..now], spawn once at deterministic time in window.
        {
      DateTime d = DateTime(start.year, start.month, start.day);
      final endDay = DateTime(now.year, now.month, now.day);
      while (!d.isAfter(endDay)) {
        final dueAt = _dailyDueAt(d, daily);
        if (dueAt.isAfter(start) && !dueAt.isAfter(now)) {
          _ensureOne(out, SpawnCadence.daily, dueAt, game, daily);
        }
        d = d.add(const Duration(days: 1));
      }
    }

    // Weekly: each Monday at 06:00 local.
        {
      DateTime w = _mondayAtHour(start, 6);
      final lastW = _mondayAtHour(now, 6);
      // If start is before the computed monday of its week, step back one week to include it when appropriate
      while (w.isAfter(start)) {
        w = w.subtract(const Duration(days: 7));
      }
      while (!w.isAfter(lastW)) {
        if (w.isAfter(start) && !w.isAfter(now)) {
          _ensureOne(out, SpawnCadence.weekly, w, game, weekly);
        }
        w = w.add(const Duration(days: 7));
      }
    }

    // Monthly: first of month 00:00.
        {
      DateTime m = DateTime(start.year, start.month, 1);
      final lastM = DateTime(now.year, now.month, 1);
      // If start is before its month start, include that month start when appropriate
      if (m.isBefore(start)) {
        // Keep as is; loop will handle
      }
      while (!m.isAfter(lastM)) {
        final dueAt = DateTime(m.year, m.month, 1); // 00:00
        if (dueAt.isAfter(start) && !dueAt.isAfter(now)) {
          _ensureOne(out, SpawnCadence.monthly, dueAt, game, monthly);
        }
        m = DateTime(m.year, m.month + 1, 1);
      }
    }

    lastTick = now;
    return out..sort((a, b) => a.dueAt.compareTo(b.dueAt));
  }

  // ---------- helpers ----------

  Duration _lifetimeFor(SpawnCadence c) {
    switch (c) {
      case SpawnCadence.daily:
        return daily.lifetime;
      case SpawnCadence.weekly:
        return weekly.lifetime;
      case SpawnCadence.monthly:
        return monthly.lifetime;
    }
  }

  /// Daily spawn time: deterministic minute in [windowStart, windowEnd)
  DateTime _dailyDueAt(DateTime day, SpawnRule rule) {
    final startMin = rule.windowStartMinute ?? (12 * 60);
    final endMin = rule.windowEndMinute ?? (18 * 60);
    final span = max(1, endMin - startMin); // guard
    final u = _seededUnit('daily:${day.year}-${day.month}-${day.day}');
    final offsetMin = (u * span).floor();
    final hh = (startMin + offsetMin) ~/ 60;
    final mm = (startMin + offsetMin) % 60;
    return DateTime(day.year, day.month, day.day, hh, mm);
    // local time
  }

  DateTime _mondayAtHour(DateTime anchor, int hour) {
    // weekday: Monday = 1 ... Sunday = 7
    final delta = (anchor.weekday - DateTime.monday);
    final monday = DateTime(anchor.year, anchor.month, anchor.day)
        .subtract(Duration(days: delta));
    return DateTime(monday.year, monday.month, monday.day, hour);
  }

  void _ensureOne(
      List<EnemyEncounter> out,
      SpawnCadence cadence,
      DateTime dueAt,
      GameData game,
      SpawnRule rule,
      ) {
    // Avoid duplicates: check any existing with same cadence and same calendar bucket
    final already = out.any((e) =>
    e.cadence == cadence &&
        _sameBucket(e.dueAt, dueAt, cadence));
    if (already) return;

    // Build an enemy deterministically based on the bucket so the same day/week/month
    // always produces the same-ish stats if needed; still uses game power for scaling.
    final enemy = Enemy.generateEnemy(game, rule.difficulty);

    out.add(EnemyEncounter(
      enemy: enemy,
      cadence: cadence,
      dueAt: dueAt,
      penaltyPts: rule.penaltyPts,
      defeated: false,
      appliedPenalty: false,
    ));
  }

  bool _sameBucket(DateTime a, DateTime b, SpawnCadence c) {
    switch (c) {
      case SpawnCadence.daily:
        return a.year == b.year && a.month == b.month && a.day == b.day;
      case SpawnCadence.weekly:
      // consider week by Monday anchor
        DateTime am = _mondayAtHour(a, 0);
        DateTime bm = _mondayAtHour(b, 0);
        return am.year == bm.year && am.month == bm.month && am.day == bm.day;
      case SpawnCadence.monthly:
        return a.year == b.year && a.month == b.month;
    }
  }

  void _applyPenalty(Player player, int penaltyPts) {
    // Simple: subtract raw points (not weighted). Clamp at 0.
    player.points = max(0, player.points - penaltyPts);
  }

  /// PREVIEW: simulate tick between [from]..[to] without mutating [lastTick].
  /// Returns the encounters you would have if the director had processed up to [to].
  Future<List<EnemyEncounter>> previewTick({
    required GameData game,
    required List<EnemyEncounter> existing,
    required DateTime from,
    required DateTime to,
  }) async {
    final saved = lastTick;
    try {
      lastTick = from;
      final out = await tickGame(
        game: game,
        existing: existing,
        nowOverride: to,
      );
      return out;
    } finally {
      lastTick = saved; // restore
    }
  }

  /// PREVIEW: get deterministic planned dueAt times for day/week/month buckets
  /// in [from]..[to] (inclusive of start buckets, exclusive of end overflow).
  /// Useful for UI introspection.
  List<Map<String, dynamic>> previewSchedule({
    required DateTime from,
    required DateTime to,
  }) {
    final items = <Map<String, dynamic>>[];

    // Daily (deterministic time in window)
        {
      DateTime d = DateTime(from.year, from.month, from.day);
      final endDay = DateTime(to.year, to.month, to.day);
      while (!d.isAfter(endDay)) {
        final due = _dailyDueAt(d, daily);
        if (!due.isBefore(from) && !due.isAfter(to)) {
          items.add({
            'cadence': SpawnCadence.daily,
            'dueAt': due,
          });
        }
        d = d.add(const Duration(days: 1));
      }
    }

    // Weekly (Mon 06:00)
        {
      // find the Monday anchor just before/at 'from'
      DateTime w = _mondayAtHour(from, 6);
      if (w.isAfter(from)) {
        w = w.subtract(const Duration(days: 7));
      }
      while (!w.isAfter(to)) {
        if (!w.isBefore(from) && !w.isAfter(to)) {
          items.add({
            'cadence': SpawnCadence.weekly,
            'dueAt': w,
          });
        }
        w = w.add(const Duration(days: 7));
      }
    }

    // Monthly (1st 00:00)
        {
      DateTime m = DateTime(from.year, from.month, 1);
      if (m.isAfter(from)) {
        m = DateTime(m.year, m.month - 1, 1);
      }
      while (!m.isAfter(DateTime(to.year, to.month, 1))) {
        final due = DateTime(m.year, m.month, 1);
        if (!due.isBefore(from) && !due.isAfter(to)) {
          items.add({
            'cadence': SpawnCadence.monthly,
            'dueAt': due,
          });
        }
        m = DateTime(m.year, m.month + 1, 1);
      }
    }

    items.sort((a, b) =>
        (a['dueAt'] as DateTime).compareTo(b['dueAt'] as DateTime));
    return items;
  }

}
