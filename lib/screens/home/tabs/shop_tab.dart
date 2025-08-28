import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:flutter_project/screens/home/home_controller.dart';
import 'package:flutter_project/actors/equipment.dart';
import 'package:flutter_project/actors/character.dart';
import 'package:flutter_project/services/daily_reward_service.dart';
import 'package:flutter_project/util/random.dart';

import '../../../data/game_repository.dart';

class ShopTab extends StatelessWidget {
  const ShopTab({super.key, required this.controller});

  final HomeController controller;

  @override
  Widget build(BuildContext context) {
    final player = controller.player;

    // Exchange rate: exactly like your previous HomeScreen
    final rate = controller.calcPointWeight(player.phase) ~/ 2 + 1;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        // EXCHANGE
        Text('Exchange', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.swap_horiz),
            title: const Text('Convert points → gold'),
            subtitle: Text('Rate: $rate pts → 1 gold (auto-scales with phase)'),
            trailing: FilledButton(
              onPressed: player.points >= rate
                  ? () async {
                      controller.updatePlayer((p) {
                        p.points -= rate;
                        p.golds += 1;
                      }, saveNow: true);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Exchanged for 1 gold.')),
                      );
                    }
                  : null,
              child: const Text('Exchange'),
            ),
          ),
        ),

        const SizedBox(height: 16),

        // LUCKY BOX
        Text('Lucky Box', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.card_giftcard),
            title: const Text('Open a Lucky Box'),
            subtitle:
                const Text('Costs 5 gold • Equipment / Character / Points'),
            trailing: FilledButton(
              onPressed: player.golds >= 5
                  ? () async {
                      // Outcome: 40% equipment, 30% character, 30% points — adjust as you like
                      final r = Random().nextDouble();
                      if (r < 0.3) {
                        controller.addEquipment(Equipment.luckyBoxEquipment(),
                            saveNow: true);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('You got an equipment!')),
                        );
                      } else if (r < 0.35) {

                        final char = Character.luckyBoxCharacter(controller.game.player.phase);
                        await GameRepository.I.addCharacterDrop(context, controller.game, char);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('A new character joined!')),
                        );
                      } else {
                        controller
                            .addPlayerPoint(10 * randomWithExpectation(0.15));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('You gained bonus points!')),
                        );
                      }
                      controller.addGolds(-5, saveNow: true);
                    }
                  : null,
              child: const Text('Open'),
            ),
          ),
        ),

        const SizedBox(height: 16),

        // DAILY REWARD
        Text('Daily Reward', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        FutureBuilder<bool>(
          future: DailyRewardService.I.canClaim(),
          builder: (context, snap) {
            final canClaim = snap.data == true;
            return Card(
              child: ListTile(
                leading: const Icon(Icons.calendar_month),
                title: Text(canClaim
                    ? 'Claim your daily reward'
                    : 'Already claimed today'),
                subtitle: const Text('(Adjust reward later)'),
                trailing: FilledButton(
                  onPressed: canClaim
                      ? () async {
                          // Baseline reward: +3 gold (easy to tweak later)
                          controller.addGolds(
                              max((randomWithExpectation(0.3) * 10).toInt(), 1),
                              saveNow: true);
                          await DailyRewardService.I.markClaimed();
                          // ignore: use_build_context_synchronously
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('Daily reward: +3 gold')),
                          );
                          (context as Element)
                              .markNeedsBuild(); // refresh the FutureBuilder
                        }
                      : null,
                  child: const Text('Claim'),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
