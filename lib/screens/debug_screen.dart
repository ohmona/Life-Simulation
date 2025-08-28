import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:flutter_project/screens/home/home_controller.dart';
import 'package:flutter_project/data/enemy_counter.dart'; // EnemyEncounter, SpawnCadence

class DebugScreen extends StatefulWidget {
  const DebugScreen({super.key, required this.controller});
  final HomeController controller;

  @override
  State<DebugScreen> createState() => _DebugScreenState();
}

class _DebugScreenState extends State<DebugScreen> {
  late final Ticker _ticker;

  @override
  void initState() {
    super.initState();

    // Listen to controller changes (spawns, ticks, etc.)
    widget.controller.addListener(_onChange);

    // Lightweight 1s ticker to refresh countdowns
    _ticker = Ticker((_) {
      if (mounted) setState(() {});
    })..start();
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChange);
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode) {
      return const Scaffold(
        body: Center(child: Text('Debug screen is only available in debug mode')),
      );
    }

    final c = widget.controller;
    final upcoming = c.encounters.where((e) => !e.defeated).toList()
      ..sort((a, b) => a.dueAt.compareTo(b.dueAt));

    final next = upcoming.isNotEmpty ? upcoming.first : null;
    final now = DateTime.now();
    final nextDelta = next != null ? next.dueAt.difference(now) : null;

    return Scaffold(
      appBar: AppBar(title: const Text('Debug — Encounters')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.schedule),
              title: const Text('Next encounter'),
              subtitle: Text(
                next == null
                    ? 'No upcoming encounters'
                    : '${next.enemy.name} • ${_cadenceLabel(next.cadence)}\n'
                    'in ${_fmtDuration(nextDelta!)} (at ${_fmtWhen(next.dueAt)})',
              ),
            ),
          ),
          const SizedBox(height: 12),

          Card(
            color: Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.5),
            child: ListTile(
              leading: const Icon(Icons.bug_report_outlined),
              title: const Text('Spawn dummy encounter (now)'),
              subtitle: const Text('Uses first enemy in game.enemies; due immediately'),
              trailing: FilledButton(
                onPressed: () {
                  final ok = c.spawnDummyEncounter(
                    dueIn: Duration.zero,
                    cadence: SpawnCadence.daily,
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        ok ? 'Spawned dummy encounter (now).' : 'No enemies available to spawn.',
                      ),
                    ),
                  );
                },
                child: const Text('Spawn now'),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.timer_outlined),
              title: const Text('Spawn dummy encounter (in 1 min)'),
              trailing: OutlinedButton(
                onPressed: () {
                  final ok = c.spawnDummyEncounter(
                    dueIn: const Duration(minutes: 1),
                    cadence: SpawnCadence.daily,
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        ok ? 'Spawned dummy encounter for +1 min.' : 'No enemies available to spawn.',
                      ),
                    ),
                  );
                },
                child: const Text('+1 min'),
              ),
            ),
          ),

          const SizedBox(height: 16),
          Text('Upcoming encounters', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),

          if (upcoming.isEmpty)
            const _Empty(title: 'No encounters queued')
          else
            ...upcoming.map((e) {
              final d = e.dueAt.difference(DateTime.now());
              final overdue = d.isNegative;
              final status = overdue
                  ? 'Overdue by ${_fmtDuration(d.abs())}'
                  : 'In ${_fmtDuration(d)}';
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.warning_amber_rounded),
                  title: Text(e.enemy.name),
                  subtitle: Text('${_cadenceLabel(e.cadence)} • $status'),
                  trailing: Text(_fmtWhen(e.dueAt)),
                ),
              );
            }),
        ],
      ),
    );
  }
}

/* ---------- small helpers ---------- */

class _Empty extends StatelessWidget {
  const _Empty({required this.title});
  final String title;
  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(title),
      ),
    );
  }
}

String _cadenceLabel(SpawnCadence c) {
  switch (c) {
    case SpawnCadence.daily:
      return 'Daily';
    case SpawnCadence.weekly:
      return 'Weekly';
    case SpawnCadence.monthly:
      return 'Monthly';
  }
}

String _fmtWhen(DateTime dt) {
  final now = DateTime.now();
  final sameDay = now.year == dt.year && now.month == dt.month && now.day == dt.day;
  final hh = dt.hour.toString().padLeft(2, '0');
  final mm = dt.minute.toString().padLeft(2, '0');
  if (sameDay) return 'today $hh:$mm';
  return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} $hh:$mm';
}

String _fmtDuration(Duration d) {
  final neg = d.isNegative;
  final dd = neg ? d.abs() : d;
  final h = dd.inHours;
  final m = dd.inMinutes.remainder(60);
  if (h > 0) return '${neg ? '-' : ''}$h h $m m';
  return '${neg ? '-' : ''}$m m';
}

/// Lightweight frame ticker (1s). Avoids Timer because we want updates when visible.
class Ticker {
  Ticker(this.onTick);
  final void Function(Duration) onTick;
  late final Stopwatch _sw = Stopwatch()..start();
  bool _running = false;

  void start() {
    if (_running) return;
    _running = true;
    _loop();
  }

  void _loop() async {
    while (_running) {
      await Future<void>.delayed(const Duration(seconds: 1));
      onTick(_sw.elapsed);
    }
  }

  void dispose() {
    _running = false;
  }
}
