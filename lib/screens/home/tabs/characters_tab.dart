import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_project/screens/home/home_controller.dart';
import 'package:flutter_project/actors/character.dart';
import 'package:flutter_project/actors/equipment.dart';
import 'package:flutter_project/screens/character_status_screen.dart';

class CharactersTab extends StatelessWidget {
  const CharactersTab({super.key, required this.controller});

  final HomeController controller;

  @override
  Widget build(BuildContext context) {
    final characters = controller.game.characters;
    final equipments = controller.game.inventory;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Characters section
        Text('Characters', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        if (characters.isEmpty)
          _EmptyCard(
            icon: Icons.person_off_outlined,
            title: 'No characters yet',
            subtitle: 'Create or recruit a character to begin your journey.',
          )
        else
          ...characters.map((c) => _characterCard(context, c, equipments)),

        const SizedBox(height: 16),
        // Inventory section
        Text('Equipment Inventory',
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        if (equipments.isEmpty)
          _EmptyCard(
            icon: Icons.inventory_2_outlined,
            title: 'Inventory is empty',
            subtitle: 'Earn or buy equipment in the Shop to equip characters.',
          )
        else
          ...equipments.map((e) => _equipmentTile(context, e)).toList(),
      ],
    );
  }

  Widget _characterCard(
      BuildContext context, Character c, List<Equipment> equipments) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8.0),
        child: Column(
          children: [
            ListTile(
              leading: CircleAvatar(child: Text(c.level.toString())),
              title: Text('${c.name} — Lv ${c.level}'),
              subtitle: Text(
                  'EXP ${c.exp} • ATK ${c.effectiveStat.attack.toStringAsFixed(1)} • DEF ${c.effectiveStat.defense.toStringAsFixed(1)}'),
              trailing: IconButton(
                icon: const Icon(Icons.info_outline),
                tooltip: 'Open status',
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CharacterStatusScreen(
                        character: c,
                        inventory: controller.game.inventory,
                        equipmentValue: _equipmentValue,
                        // your helper
                        onRemoveFromInventory: (eq) => controller
                            .sellInventoryEquipment(eq, saveNow: true),
                        onAwardDirectPoints: (pts) =>
                            controller.addDirectPoints(pts, saveNow: true),
                        requestSave: ({bool immediate = false}) =>
                            controller.save(immediate: immediate),
                        onEquipToCharacter: (ch, eq) =>
                            controller.equipToCharacter(
                                character: ch, eq: eq, saveNow: true),
                        onUnequip: (ch, eq) => controller.unequipFromCharacter(
                            character: ch, eq: eq, saveNow: true),
                        onSellEquipped: (ch, eq) =>
                            controller.sellEquippedEquipment(
                                character: ch, eq: eq, saveNow: true),
                      ),
                    ),
                  );
                },
              ),
            ),
            // Equipped list
            if (c.equipped.isNotEmpty) ...[
              const Divider(height: 1),
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: c.equipped.length,
                itemBuilder: (context, idx) {
                  final eq = c.equipped[idx];
                  return ListTile(
                    dense: true,
                    leading: const Icon(Icons.workspace_premium_outlined),
                    title: Text(eq.name),
                    subtitle:
                        Text('ATK +${eq.attackBoost.toStringAsFixed(1)} • '
                            'DEF +${eq.defenseBoost.toStringAsFixed(1)} • '
                            'HP +${eq.hpBoost.toStringAsFixed(1)}'),
                    trailing: Wrap(spacing: 6, children: [
                      if (kDebugMode) OutlinedButton(
                        onPressed: () {
                          controller.unequipFromCharacter(
                              character: c, eq: eq, saveNow: true);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('Unequipped to inventory')),
                          );
                        },
                        child: const Text('Unequip'),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          controller.sellEquippedEquipment(
                              character: c, eq: eq, saveNow: true);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content:
                                    Text('Sold equipped item for +1 gold')),
                          );
                        },
                        icon: const Icon(Icons.sell_outlined),
                        label: const Text('Sell'),
                      ),
                    ]),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// A simple value function for an Equipment item.
  /// If your Equipment has a dedicated property (e.g. `price`, `value`), return that instead.
  int _equipmentValue(Equipment e) {
    final atk = e.attackBoost;
    final def = e.defenseBoost;
    final hp = e.hpBoost;
    final v = atk + def + hp;
    // Normalize to an int-ish value; tweak weights if needed
    return v.round();
  }

  Widget _equipmentTile(BuildContext context, Equipment e) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: const Icon(Icons.shield_outlined),
        title: Text(e.name),
        subtitle: Text('Value ${_equipmentValue(e)} • '
            'ATK +${e.attackBoost.toStringAsFixed(1)} • '
            'DEF +${e.defenseBoost.toStringAsFixed(1)} • '
            'HP +${e.hpBoost.toStringAsFixed(1)}'),
        trailing: TextButton.icon(
          icon: const Icon(Icons.sell_outlined),
          label: const Text('Sell'),
          onPressed: () {
            final ok = controller.sellInventoryEquipment(e, saveNow: true);
            if (ok) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Sold for +1 gold')),
              );
            }
          },
        ),
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.icon, required this.title, this.subtitle});

  final IconData icon;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: cs.onSurfaceVariant),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(subtitle!,
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
