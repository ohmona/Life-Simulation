import 'package:flutter/material.dart';
import 'package:flutter_project/actors/character.dart';

Future<Character?> showReleaseCharacterDialog({
  required BuildContext context,
  required List<Character> current,
  required Character incoming,
}) async {
  Character? selected;

  return showDialog<Character?>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) {
      return AlertDialog(
        title: const Text('Party is full'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('You have already 6 characters.'),
            const SizedBox(height: 8),
            Text('Incoming: ${incoming.name} (Lv ${incoming.level})'),
            const SizedBox(height: 16),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('Select one to release:'),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 220,
              width: double.maxFinite,
              child: ListView.builder(
                itemCount: current.length,
                itemBuilder: (_, i) {
                  final c = current[i];
                  return RadioListTile<Character>(
                    value: c,
                    groupValue: selected,
                    onChanged: (v) => selected = v,
                    title: Text('${c.name} (Lv ${c.level})'),
                    subtitle: Text(
                        'HP ${c.stat.hp.toStringAsFixed(0)} • ATK ${c.stat.attack.toStringAsFixed(0)} • DEF ${c.stat.defense.toStringAsFixed(0)}'),
                  );
                },
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (selected == null) return;
              Navigator.of(ctx).pop(selected);
            },
            child: const Text('Release & Recruit'),
          ),
        ],
      );
    },
  );
}
