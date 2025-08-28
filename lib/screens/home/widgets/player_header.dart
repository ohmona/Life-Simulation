import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_project/screens/home/home_controller.dart';

class PlayerHeader extends StatelessWidget {
  const PlayerHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.watch<HomeController>();
    final t = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          _Chip(icon: Icons.stars, label: 'Points', value: c.player.points),
          const SizedBox(width: 8),
          _Chip(icon: Icons.attach_money, label: 'Gold', value: c.player.golds),
          const SizedBox(width: 8),
          _Chip(icon: Icons.timeline, label: 'Phase', value: c.player.phase),
          const Spacer(),
          if (kDebugMode)
            Text('Weight: ${c.calcPointWeight(c.player.phase)}',
                style: t.textTheme.labelSmall),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: t.colorScheme.outlineVariant),
      ),
      child: Row(children: [
        Icon(icon, size: 16),
        const SizedBox(width: 6),
        Text('$label: $value', style: t.textTheme.labelMedium),
      ]),
    );
  }
}
