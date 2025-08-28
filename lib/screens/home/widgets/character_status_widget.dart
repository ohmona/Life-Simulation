import 'package:flutter/material.dart';
import 'package:flutter_project/actors/character.dart';

class CharacterStatusWidget extends StatelessWidget {
  const CharacterStatusWidget({super.key, required this.character});
  final Character character;

  @override
  Widget build(BuildContext context) {
    // ✅ Use the computed, non-mutating stats
    final s = character.effectiveStat;

    return Card(
      margin: const EdgeInsets.all(12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              character.name,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              'Level ${character.level} • EXP ${character.exp}/${character.requiredExp}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const Divider(height: 16),
            _statRow('HP', s.hp),
            _statRow('ATK', s.attack),
            _statRow('DEF', s.defense),
            _rateRow('DEF Rate', s.defenseRate),
            _rateRow('Crit Rate', s.criticalRate),
            _rateRow('Dodge', s.dodgeRate),
            const SizedBox(height: 8),
            Text('Acquired Phase: ${character.acquiredPhase}'),
            Text('Equipped: ${character.equipped.length} item(s)'),
          ],
        ),
      ),
    );
  }

  Widget _statRow(String label, double value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Text('$label: ${value.toStringAsFixed(1)}'),
    );
  }

  Widget _rateRow(String label, double value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Text('$label: ${(value * 100).toStringAsFixed(1)}%'),
    );
  }
}
