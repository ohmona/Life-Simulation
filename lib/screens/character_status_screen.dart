import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_project/actors/character.dart';
import 'package:flutter_project/actors/equipment.dart';

/// A status screen that shows a Character's info, equipped items, and the
/// global inventory so you can equip/unequip/sell items.
///
/// Required callbacks are passed in from the caller (e.g., CharactersTab / controller)
/// so this screen stays dumb and UI-only.
class CharacterStatusScreen extends StatefulWidget {
  const CharacterStatusScreen({
    super.key,
    required this.character,
    required this.inventory,
    required this.equipmentValue,
    required this.onRemoveFromInventory, // (inventory) sell/remove
    required this.onAwardDirectPoints,
    required this.requestSave,
    this.onEquipToCharacter,   // (character, eq)
    this.onUnequip,            // (character, eq) -> move back to inventory
    this.onSellEquipped,       // (character, eq) -> delete + gold
  });

  final Character character;

  /// Global inventory list (mutable upstream; we re-render after callbacks).
  final List<Equipment> inventory;

  /// Computes a display value for an equipment (for UI only).
  final int Function(Equipment) equipmentValue;

  /// Called to remove/sell an item from the global inventory (e.g., +1 gold).
  final void Function(Equipment) onRemoveFromInventory;

  /// Award raw points to the player (e.g., debug or rewards).
  final void Function(int) onAwardDirectPoints;

  /// Ask the repository to save now (debounced or immediate).
  final Future<void> Function({bool immediate}) requestSave;

  /// Equip: move item from inventory -> character.equipped
  final void Function(Character, Equipment)? onEquipToCharacter;

  /// Unequip: move item from character.equipped -> inventory
  final void Function(Character, Equipment)? onUnequip;

  /// Sell an equipped item: remove from character.equipped, +gold, save
  final void Function(Character, Equipment)? onSellEquipped;

  @override
  State<CharacterStatusScreen> createState() => _CharacterStatusScreenState();
}

class _CharacterStatusScreenState extends State<CharacterStatusScreen> {
  Character get c => widget.character;

  String _formatBonuses(Equipment e) {
    final parts = <String>[];
    // Use > 0.0 check to ignore tiny floating noise; tweak threshold if needed
    if (e.attackBoost.abs() > 0.0001) {
      parts.add('ATK +${e.attackBoost.toStringAsFixed(1)}');
    }
    if (e.defenseBoost.abs() > 0.0001) {
      parts.add('DEF +${e.defenseBoost.toStringAsFixed(1)}');
    }
    if (e.hpBoost.abs() > 0.0001) {
      parts.add('HP +${e.hpBoost.toStringAsFixed(1)}');
    }
    return parts.isEmpty ? 'No bonuses' : parts.join(' • ');
  }


  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text('${c.name} — Lv ${c.level}'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          // ==== Character summary ====
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: DefaultTextStyle(
                style: t.textTheme.bodyMedium!,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Stats', style: t.textTheme.titleLarge),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      children: [
                        _kv('Level', '${c.level}'),
                        _kv('EXP', '${c.exp}'),
                        _kv('HP', c.effectiveStat.hp.toStringAsFixed(1)),
                        _kv('ATK', c.effectiveStat.attack.toStringAsFixed(1)),
                        _kv('DEF', c.effectiveStat.defense.toStringAsFixed(1)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (c.levelUps.isNotEmpty)
                      Text('Level-ups: ${c.levelUps.length} (hp/atk/def gains recorded)'),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // ==== Equipped section ====
          Text('Equipped', style: t.textTheme.titleLarge),
          const SizedBox(height: 8),
          if (c.equipped.isEmpty)
            _EmptyCard(
              icon: Icons.style_outlined,
              title: 'No equipment equipped',
              subtitle: 'Equip items from your inventory below.',
            )
          else
            ...c.equipped.map((eq) => _equippedTile(context, eq)).toList(),

          const SizedBox(height: 16),

          // ==== Inventory section ====
          Text('Inventory', style: t.textTheme.titleLarge),
          const SizedBox(height: 8),
          if (widget.inventory.isEmpty)
            _EmptyCard(
              icon: Icons.inventory_2_outlined,
              title: 'Inventory is empty',
              subtitle: 'Find or buy equipment to equip your character.',
            )
          else
            ...widget.inventory
                .map((e) => _inventoryTile(context, e))
                .toList(),

          const SizedBox(height: 16),

          // ==== Utilities / Debug ====
          if (kDebugMode) Row(
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.save_outlined),
                onPressed: () => widget.requestSave(immediate: true),
                label: const Text('Save Now'),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.add),
                onPressed: () {
                  widget.onAwardDirectPoints(10);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Awarded +10 points')),
                  );
                  setState(() {});
                },
                label: const Text('+10 pts'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --- Tiles ---

  Widget _equippedTile(BuildContext context, Equipment eq) {
    final t = Theme.of(context);
    return Card(
      child: ListTile(
        leading: const Icon(Icons.workspace_premium_outlined),
        title: Text(eq.name),
        subtitle: Text(
          _formatBonuses(eq),
          style: t.textTheme.bodySmall,
        ),
        trailing: Wrap(
          spacing: 6,
          children: [
            if (kDebugMode) OutlinedButton(
              onPressed: widget.onUnequip == null
                  ? null
                  : () {
                widget.onUnequip!(c, eq);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Unequipped to inventory')),
                );
                setState(() {});
              },
              child: const Text('Unequip'),
            ),
            TextButton.icon(
              onPressed: widget.onSellEquipped == null
                  ? null
                  : () {
                widget.onSellEquipped!(c, eq);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Sold equipped item for +1 gold')),
                );
                setState(() {});
              },
              icon: const Icon(Icons.sell_outlined),
              label: const Text('Sell'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _inventoryTile(BuildContext context, Equipment e) {
    final t = Theme.of(context);
    final value = widget.equipmentValue(e);
    return Card(
      child: ListTile(
        leading: const Icon(Icons.shield_outlined),
        title: Text(e.name),
        subtitle: Text(
          'Value ${value} • ${_formatBonuses(e)}',
          style: t.textTheme.bodySmall,
        ),

        trailing: Wrap(
          spacing: 6,
          children: [
            OutlinedButton(
              onPressed: widget.onEquipToCharacter == null
                  ? null
                  : () {
                widget.onEquipToCharacter!(c, e);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Equipped to ${c.name}')),
                );
                setState(() {});
              },
              child: const Text('Equip'),
            ),
            TextButton.icon(
              onPressed: () {
                widget.onRemoveFromInventory(e); // sell/remove from inventory (+gold upstream)
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Sold for +1 gold')),
                );
                setState(() {});
              },
              icon: const Icon(Icons.sell_outlined),
              label: const Text('Sell'),
            ),
          ],
        ),
      ),
    );
  }
}

// --- Small helpers ---

Widget _kv(String k, String v) {
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text('$k: ', style: const TextStyle(fontWeight: FontWeight.w600)),
      Text(v),
    ],
  );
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
        padding: const EdgeInsets.all(16),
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
                    Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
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
