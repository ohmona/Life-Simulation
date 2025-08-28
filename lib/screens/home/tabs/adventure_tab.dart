import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_project/screens/home/home_controller.dart';
import 'package:flutter_project/actors/adventure.dart';
import 'package:flutter_project/screens/timer_screen.dart';
import 'package:flutter_project/screens/exploration_screen.dart';
import 'package:flutter_project/actors/focus_session_result.dart';
import 'package:flutter_project/actors/todo_session_result.dart';

class AdventureTab extends StatelessWidget {
  const AdventureTab({super.key, required this.controller});
  final HomeController controller;

  @override
  Widget build(BuildContext context) {
    final advs = controller.adventures;
    return Column(
      children: [
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: advs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final adv = advs[i];
              final cs = Theme.of(context).colorScheme;
              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: cs.primaryContainer,
                    child: Icon(
                      adv is FocusAdventure ? Icons.timer : Icons.checklist,
                      color: cs.onPrimaryContainer,
                    ),
                  ),
                  title: Text(adv.name),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      adv is FocusAdventure
                          ? 'Focus ${adv.focusTime} min • Rest ${adv.restTime} min'
                          : _todoSubtitle(adv as TodoAdventure),
                    ),
                  ),
                  trailing: Wrap(
                    spacing: 4,
                    children: [
                      IconButton(
                        tooltip: 'Start',
                        icon: const Icon(Icons.play_arrow_rounded),
                        onPressed: () async {
                          if (adv is FocusAdventure) {
                            final result = await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => TimerScreen(adventure: adv),
                              ),
                            );
                            if (result is FocusSessionResult) {
                              final absHours = _absFocusHours(result);
                              final expPts = _expFromAbsHours(absHours);
                              controller.addPlayerPoint(absHours);
                              controller.addCharacterExp(expPts);
                              _showGainedSnack(context, absHours, controller.player.phase);
                            }
                          } else if (adv is TodoAdventure) {
                            final result = await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ExplorationScreen(todoAdventure: adv),
                              ),
                            );
                            if (result is TodoSessionResult) {
                              final absHours = _absTodoHours(result);
                              final expPts = _expFromAbsHours(absHours);
                              controller.addPlayerPoint(absHours);
                              controller.addCharacterExp(expPts);
                              _showGainedSnack(context, absHours, controller.player.phase);
                            }
                          }
                        },
                      ),
                      IconButton(
                        tooltip: 'Remove',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => controller.removeAdventureAt(i, saveNow: true),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: FilledButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('New Adventure'),
              onPressed: () async {
                final adv = await showAdventureCreatorDialog(context); // EXACTLY as before
                if (adv != null) {
                  controller.addAdventure(adv, saveNow: true);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Added adventure: ${adv.name}')),
                  );
                }
              },
            ),
          ),
        ),
      ],
    );
  }
}

String _todoSubtitle(TodoAdventure adv) =>
    'Todos ${adv.todoList.length} • Exp ${adv.expectedTime} • Unc ${adv.uncertainty.toStringAsFixed(2)}';

void _showGainedSnack(BuildContext context, double absHours, int phase) {
  final projected = (absHours * _calcPointWeight(phase)).toInt();
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        'Worked ${absHours.toStringAsFixed(2)}h → +$projected pts',
      ),
    ),
  );
}

// Local copies of math helpers (kept here to avoid tight coupling)
double _absFocusHours(FocusSessionResult r) {
  final effectiveSecs = r.focusSeconds +
      0.5 * r.focusOvershootSeconds -
      1.0 * r.restOvershootSeconds;
  return effectiveSecs > 0 ? effectiveSecs / 3600.0 : 0.0;
}

double _absTodoHours(TodoSessionResult r) {
  final effectiveSecs = r.totalWorkSeconds - r.restOvershootSeconds;
  return effectiveSecs > 0 ? effectiveSecs / 3600.0 : 0.0;
}

int _expFromAbsHours(double absHours) => absHours.isFinite
    ? (absHours <= 0 ? 1 : absHours.round().clamp(1, 1 << 30))
    : 1;

int _calcPointWeight(int phase) => pow(phase, 17 / 10).toInt();