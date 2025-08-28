import 'package:flutter/material.dart';
import 'package:flutter_project/actors/equipment.dart';

typedef ValueOf = int Function(Equipment e);

class EquipmentInventoryScreen extends StatelessWidget {
  const EquipmentInventoryScreen({
    Key? key,
    required this.inventory,
    required this.valueOf,
    required this.onSell, // removes item & awards points
  }) : super(key: key);

  final List<Equipment> inventory;
  final ValueOf valueOf;
  final void Function(int index) onSell;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Equipment Inventory')),
      body: inventory.isEmpty
          ? Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.backpack_outlined, size: 56, color: cs.onSurfaceVariant),
              const SizedBox(height: 12),
              Text('No equipment yet', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 6),
              Text('Loot items from the shop or gameplay.',
                  style: TextStyle(color: cs.onSurfaceVariant)),
            ],
          ),
        ),
      )
          : ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        itemCount: inventory.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          final e = inventory[i];
          final price = valueOf(e);
          return Card(
            child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.shield)),
              title: Text(e.name),
              subtitle: Text(
                'HP +${e.hpBoost.toStringAsFixed(1)} • '
                    'ATK +${e.attackBoost.toStringAsFixed(1)} • '
                    'DEF +${e.defenseBoost.toStringAsFixed(1)} • '
                    'DR +${(e.defenseRateBoost * 100).toStringAsFixed(1)}% • '
                    'CRIT +${(e.criticalRateBoost * 100).toStringAsFixed(1)}% • '
                    'DODGE +${(e.dodgeRateBoost * 100).toStringAsFixed(1)}%',
              ),
              trailing: FilledButton.icon(
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Sell equipment?'),
                      content: Text('Convert "${e.name}" to $price points?'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sell')),
                      ],
                    ),
                  );
                  if (ok == true) onSell(i);
                },
                icon: const Icon(Icons.sell_outlined),
                label: Text('$price pts'),
              ),
            ),
          );
        },
      ),
    );
  }
}
