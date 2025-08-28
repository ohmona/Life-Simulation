import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:flutter_project/screens/home/home_controller.dart';
import 'package:flutter_project/data/enemy_counter.dart';   // EnemyEncounter, SpawnCadence
import 'package:flutter_project/screens/combat_screen.dart';
import 'package:flutter_project/actors/character.dart';

import '../../../services/enemy_director.dart';

class DashboardTab extends StatelessWidget {
  const DashboardTab({super.key, required this.controller});
  final HomeController controller;

  @override
  Widget build(BuildContext context) {
    final encounters = List.of(controller.encounters);
    encounters.sort((a, b) => a.dueAt.compareTo(b.dueAt));

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (kDebugMode) ...[
          Card(
            color: Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.5),
            child: ListTile(
              leading: const Icon(Icons.bug_report_outlined),
              title: const Text('Debug: Spawn dummy encounter'),
              subtitle: const Text('Uses the first enemy in game.enemies. Due in 1 minute.'),
              trailing: FilledButton(
                onPressed: () {
                  final ok = controller.spawnDummyEncounter();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(ok
                          ? 'Dummy encounter spawned.'
                          : 'No enemies available to spawn.'),
                    ),
                  );
                },
                child: const Text('Spawn'),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],

        if (encounters.isEmpty)
          _Empty(
            title: 'No encounters yet',
            subtitle: 'Explore or wait for spawns.',
          )
        else
          ...List.generate(encounters.length, (i) {
            final e = encounters[i];
            final now = DateTime.now();
            final overdue = !e.defeated && e.dueAt.isBefore(now);
            final duration = e.dueAt.difference(now);
            final statusText = e.defeated
                ? 'Defeated'
                : overdue
                ? 'Overdue by ${_fmtDuration(duration.abs())}'
                : 'Due in ${_fmtDuration(duration)}';
            final lifetime = EnemyDirector.I.daily.lifetime; // default
            Duration l;
            switch (e.cadence) {
              case SpawnCadence.daily:
                l = EnemyDirector.I.daily.lifetime;
                break;
              case SpawnCadence.weekly:
                l = EnemyDirector.I.weekly.lifetime;
                break;
              case SpawnCadence.monthly:
                l = EnemyDirector.I.monthly.lifetime;
                break;
            }
            final expired = DateTime.now().isAfter(e.dueAt.add(l));

            final canFight = !e.defeated && !expired && controller.game.characters.isNotEmpty;

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                leading: const Icon(Icons.warning_amber_rounded),
                title: Text(e.enemy.name),
                subtitle: Text('${_cadenceLabel(e.cadence)} • Due ${_fmtWhen(e.dueAt)}'),
                trailing: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    _StatusChip(
                      text: e.defeated
                          ? 'Defeated'
                          : expired
                          ? 'Expired'
                          : (overdue ? 'Overdue by ${_fmtDuration(duration.abs())}'
                          : 'Due in ${_fmtDuration(duration)}'),
                      kind: e.defeated
                          ? ChipKind.ok
                          : expired
                          ? ChipKind.warn
                          : (overdue ? ChipKind.warn : ChipKind.info),
                    ),
                    if (canFight)
                      FilledButton.icon(
                        icon: const Icon(Icons.sports_martial_arts),
                        label: const Text('Fight'),
                        onPressed: () async {
                          final party = await _pickPartyDialog(context, controller);
                          if (party == null || party.isEmpty) return;
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => CombatScreen(characters: party, enemies: [e.enemy]),
                            ),
                          );
                        },
                      ),

                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}

/* ---------- Helpers & small widgets ---------- */

enum ChipKind { ok, warn, info }

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.text, this.kind = ChipKind.info});
  final String text;
  final ChipKind kind;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Color bg;
    Color fg;
    switch (kind) {
      case ChipKind.ok:
        bg = cs.secondaryContainer;
        fg = cs.onSecondaryContainer;
        break;
      case ChipKind.warn:
        bg = cs.errorContainer;
        fg = cs.onErrorContainer;
        break;
      case ChipKind.info:
      default:
        bg = cs.surfaceVariant;
        fg = cs.onSurfaceVariant;
        break;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(text, style: TextStyle(color: fg)),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.title, this.subtitle});
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(title, style: t.textTheme.titleMedium),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(subtitle!, style: t.textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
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

Future<List<Character>?> _pickPartyDialog(
    BuildContext context,
    HomeController controller,
    ) async {
  final all = controller.game.characters;
  if (all.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No characters available. Recruit some first.')),
    );
    return null;
  }
  final selected = <int>{};

  return showDialog<List<Character>>(
    context: context,
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setState) {
          final canConfirm = selected.isNotEmpty && selected.length <= 3;
          return AlertDialog(
            title: const Text('Choose your party (1–3)'),
            content: SizedBox(
              width: 360,
              height: 340,
              child: ListView.separated(
                itemCount: all.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final c = all[i];
                  final isChecked = selected.contains(i);
                  return CheckboxListTile(
                    value: isChecked,
                    onChanged: (v) {
                      setState(() {
                        if (v == true) {
                          if (selected.length < 3) selected.add(i);
                        } else {
                          selected.remove(i);
                        }
                      });
                    },
                    title: Text('${c.name} — Lv ${c.level}'),
                    subtitle: Text(
                      'ATK ${c.stat.attack.toStringAsFixed(1)} • '
                          'DEF ${c.stat.defense.toStringAsFixed(1)}',
                    ),
                  );
                },
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: canConfirm
                    ? () => Navigator.pop(
                  context,
                  selected.map((i) => all[i]).toList(),
                )
                    : null,
                child: const Text('Start Combat'),
              ),
            ],
          );
        },
      );
    },
  );
}
