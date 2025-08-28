import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_project/screens/home/home_controller.dart';
import 'package:flutter_project/services/enemy_director.dart';
import 'package:flutter_project/data/enemy_counter.dart';

class SpawnDebugScreen extends StatefulWidget {
  const SpawnDebugScreen({super.key, required this.controller});
  final HomeController controller;

  @override
  State<SpawnDebugScreen> createState() => _SpawnDebugScreenState();
}

class _SpawnDebugScreenState extends State<SpawnDebugScreen> {
  DateTime _from = DateTime.now().subtract(const Duration(days: 7));
  DateTime _to = DateTime.now().add(const Duration(days: 7));
  bool _busy = false;

  HomeController get c => widget.controller;

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode) {
      return const Scaffold(
        body: Center(child: Text('Spawn debugger is only available in debug mode')),
      );
    }

    final dir = EnemyDirector.I;
    final now = DateTime.now();
    final lastTickGameIso = c.game.lastEnemyTickIso;
    final lastTickGame = lastTickGameIso != null ? DateTime.tryParse(lastTickGameIso) : null;

    return Scaffold(
      appBar: AppBar(title: const Text('Spawn Debugger')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          // Status cards
          _kvCard('Now', _fmtWhen(now)),
          _kvCard('Director.lastTick', dir.lastTick != null ? _fmtWhen(dir.lastTick!) : 'null'),
          _kvCard('Game.lastEnemyTickIso', lastTickGame != null ? _fmtWhen(lastTickGame) : 'null'),
          _kvCard('Encounters (active)', '${c.encounters.where((e) => !e.defeated).length}'),
          const SizedBox(height: 8),

          // Actions
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton.icon(
              icon: const Icon(Icons.refresh),
              label: const Text('Tick now'),
              onPressed: _busy ? null : () => _do(() => c.tickEncounters(saveNow: true)),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.bug_report_outlined),
              label: const Text('Spawn dummy (now)'),
              onPressed: _busy ? null : () => _do(() {
                final ok = c.spawnDummyEncounter(dueIn: Duration.zero);
                _snack(context, ok ? 'Spawned dummy now' : 'No enemies available');
              }),
            ),
          ]),
          const SizedBox(height: 16),

          // Range pickers
          Text('Preview window', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: _dateField(context, 'From', _from, (d) => setState(() => _from = d))),
            const SizedBox(width: 8),
            Expanded(child: _dateField(context, 'To', _to, (d) => setState(() => _to = d))),
          ]),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.remove_red_eye_outlined),
            label: const Text('Preview schedule'),
            onPressed: _busy ? null : () async {
              final items = EnemyDirector.I.previewSchedule(from: _from, to: _to);
              _showPreviewDialog(context, items);
            },
          ),
          const SizedBox(height: 16),

          // Simulate tick A→B (non-mutating)
          Text('Simulate tick (non-mutating)', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.fast_forward),
            label: const Text('Simulate from "From" → "To"'),
            onPressed: _busy ? null : () async {
              await _do(() async {
                final preview = await EnemyDirector.I.previewTick(
                  game: c.game,
                  existing: c.encounters,
                  from: _from,
                  to: _to,
                );
                _showEncounterList(context, preview, title: 'Preview Encounters (A→B)');
              });
            },
          ),
          const SizedBox(height: 16),

          // Live list of current (post-tick) encounters
          Text('Current encounters', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          ...c.encounters.map((e) => Card(
            child: ListTile(
              leading: const Icon(Icons.warning_amber_rounded),
              title: Text(e.enemy.name),
              subtitle: Text('${_cadenceLabel(e.cadence)} • due ${_fmtWhen(e.dueAt)}'),
              trailing: Text(e.defeated ? 'Defeated' : 'Active'),
            ),
          )),
          if (c.encounters.isEmpty)
            const Card(child: ListTile(title: Text('None'))),
        ],
      ),
    );
  }

  Future<void> _do(FutureOr<void> Function() fn) async {
    setState(() => _busy = true);
    try {
      await fn();
      setState(() {});
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _kvCard(String k, String v) {
    return Card(
      child: ListTile(
        dense: true,
        title: Text(k),
        trailing: Text(v),
      ),
    );
  }

  Widget _dateField(
      BuildContext context,
      String label,
      DateTime value,
      void Function(DateTime) onSet,
      ) {
    final text = _fmtWhen(value);
    return OutlinedButton(
      onPressed: () async {
        final d = await showDatePicker(
          context: context,
          initialDate: value,
          firstDate: DateTime(2020),
          lastDate: DateTime(2100),
        );
        if (d == null) return;
        final t = await showTimePicker(
          context: context,
          initialTime: TimeOfDay(hour: value.hour, minute: value.minute),
        );
        final picked = DateTime(
          d.year, d.month, d.day, t?.hour ?? value.hour, t?.minute ?? value.minute,
        );
        onSet(picked);
      },
      child: Align(
        alignment: Alignment.centerLeft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [Text(label), const SizedBox(height: 2), Text(text)],
        ),
      ),
    );
  }

  void _showPreviewDialog(BuildContext context, List<Map<String, dynamic>> items) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Planned due times'),
        content: SizedBox(
          width: 420,
          height: 420,
          child: ListView(
            children: items
                .map((m) => ListTile(
              leading: const Icon(Icons.event),
              title: Text(_cadenceLabel(m['cadence'] as SpawnCadence)),
              trailing: Text(_fmtWhen(m['dueAt'] as DateTime)),
            ))
                .toList(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
        ],
      ),
    );
  }

  void _showEncounterList(BuildContext context, List<EnemyEncounter> list, {required String title}) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 520,
          height: 520,
          child: ListView(
            children: list
                .map((e) => ListTile(
              leading: const Icon(Icons.android),
              title: Text(e.enemy.name),
              subtitle: Text('${_cadenceLabel(e.cadence)} • due ${_fmtWhen(e.dueAt)}'),
            ))
                .toList(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
        ],
      ),
    );
  }
}

/* ------- small helpers ------- */

String _fmtWhen(DateTime dt) {
  final hh = dt.hour.toString().padLeft(2, '0');
  final mm = dt.minute.toString().padLeft(2, '0');
  return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} $hh:$mm';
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

void _snack(BuildContext ctx, String msg) {
  ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(msg)));
}
