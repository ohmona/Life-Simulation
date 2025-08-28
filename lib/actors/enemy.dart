import 'package:flutter_project/actors/actor.dart';
import 'package:flutter_project/data/game_data.dart';
import 'package:flutter_project/util/names.dart';
import 'package:flutter_project/util/random.dart';

enum EnemyDifficulty { easy, normal, hard }

class Enemy extends Actor {
  Enemy({
    required super.name,
    required super.stat,
  });

  factory Enemy.generateEnemy(GameData game, EnemyDifficulty difficulty) {
    // --- Difficulty scalars ---
    double difficultyMeter = 1.0;
    double levelSum = 0.0;
    double phaseSum = 0.0;
    final count = game.characters.length;

    for (var c in game.characters) {
      levelSum += c.level;
      phaseSum += c.acquiredPhase;
    }

    // If no characters yet, keep sensible baselines
    final avgPhase = count > 0 ? (phaseSum / count) : 1.0;
    difficultyMeter += levelSum;                 // baseline + levels
    difficultyMeter = difficultyMeter * avgPhase;

    // --- Base stats ---
    double hp     = 50 * difficultyMeter * (1 + 2 * randomWithExpectation(0.5));
    double attack =  7 * difficultyMeter * (1 + 2 * randomWithExpectation(0.5));
    double defense=  7 * difficultyMeter * (1 + 2 * randomWithExpectation(0.5));

    double defenseRate = 0.3;
    double criticalRate = 0.1;
    double dodgeRate = 0.05;

    switch (difficulty) {
      case EnemyDifficulty.easy:
        defenseRate = 0.2;
        criticalRate = 0.05;
        dodgeRate = 0.0;
        hp     *= 0.5;
        attack *= 0.5;
        defense*= 0.5;
        break;
      case EnemyDifficulty.normal:
        break;
      case EnemyDifficulty.hard:
        defenseRate = 0.5;
        criticalRate = 0.3;
        dodgeRate = 0.2;
        hp     *= 2.0;
        attack *= 2.0;
        defense*= 2.0;
        break;
    }

    // --- Random tweaks: multiply, don't overwrite ---
    for (int i = 0; i < 2; i++) {
      final r = randomInt(1, 3); // assuming inclusive
      final scale = 1 + 2 * randomWithExpectation(0.8);
      switch (r) {
        case 1:
          hp *= scale;            // ❗ was: hp = ...
          break;
        case 2:
          attack *= scale;        // ❗ was: attack = ...
          break;
        case 3:
        default:
          defense *= scale;       // ❗ was: defense = ...
          break;
      }
    }

    return Enemy(
      name: generateEnemyName(),
      stat: Stat(
        hp: hp,
        attack: attack,
        defense: defense,
        defenseRate: defenseRate,
        criticalRate: criticalRate,
        dodgeRate: dodgeRate,
      ),
    );
  }

}
