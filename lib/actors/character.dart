import 'dart:math';

import 'package:flutter_project/actors/actor.dart';
import 'package:flutter_project/util/names.dart';
import 'package:flutter_project/util/random.dart';

import '../data/game_rules.dart';
import 'equipment.dart';

class LevelUp {
  LevelUp({required this.hp, required this.attack, required this.defense});

  double hp, attack, defense;
}

class Character extends Actor {
  Character({
    required super.name,
    required super.stat,
    required this.level,
    required this.exp,
    required this.equipmentList,
    required this.levelUps,
    required this.acquiredPhase,
    List<Equipment>? equipped,
  }) : equipped = equipped ?? [];

  late List<LevelUp> levelUps;
  late List<Equipment> equipmentList;
  late int level;
  late int exp;
  late int acquiredPhase;

  /// Items currently worn by the character (used for stat calculation)
  List<Equipment> equipped;

  int get equippedCount => equipped.length;
  bool get canEquipMore => equippedCount < GameRules.maxEquipmentPerCharacter;

  factory Character.luckyBoxCharacter(int phase) {
    double healthBoost = 1;
    double attackBoost = 1;
    double defenseBoost = 1;

    for (int i = 0; i < 2; i++) {
      int result = randomInt(1, 3);
      switch (result) {
        case 1:
          healthBoost = 1 + 2 * randomWithExpectation(0.8);
          break;
        case 2:
          attackBoost = 1 + 2 * randomWithExpectation(0.8);
          break;
        case 3:
          defenseBoost = 1 + 2 * randomWithExpectation(0.8);
          break;
        default:
          break;
      }
    }

    return Character(
      name: generateCharacterName(),
      stat: Stat(
        hp: 50 * healthBoost,
        attack: 5 * attackBoost,
        defense: 5 * defenseBoost,
        defenseRate: 0.3,
        criticalRate: 0.1,
        dodgeRate: 0.03,
      ),
      level: 1,
      exp: 0,
      equipmentList: [],
      levelUps: [],
      acquiredPhase: phase,
    );
  }

  /// (Optional legacy) If you keep this, apply *equipped* items only.
  void applyEquipment() {
    for (var e in equipped) {
      stat.hp += e.hpBoost * level;
      stat.attack += e.attackBoost * level;
      stat.defense += e.defenseBoost * level;
      stat.defenseRate += e.defenseRateBoost * level;
      stat.criticalRate += e.criticalRateBoost * level;
      stat.dodgeRate += e.dodgeRateBoost * level;
    }
  }

  void applyLevelUp() {
    for (var u in levelUps) {
      stat.hp += u.hp;
      stat.attack += u.attack;
      stat.defense += u.defense;
    }
  }

  void applyAcquiredPhase() {
    const double phaseMultiplier = 1.3;
    stat.hp *= max((acquiredPhase - 1) * phaseMultiplier, 1);
    stat.attack *= max((acquiredPhase - 1) * phaseMultiplier, 1);
    stat.defense *= max((acquiredPhase - 1) * phaseMultiplier, 1);
  }

  static int calcReqExp(int level) {
    if (level <= 9) return 5;
    if (level <= 19) return 10;
    if (level <= 24) return 20;
    return 30;
  }

  /// Returns true if equipped; false if at cap.
  bool tryEquip(Equipment item) {
    if (!canEquipMore) return false;
    equipped.add(item);
    return true;
  }

  /// Optional: remove one item from this character (by reference)
  bool tryUnequip(Equipment item) {
    return equipped.remove(item);
  }

  printData() {
    print(name);
    print(stat.hp);
    print(stat.attack);
    print(stat.defense);
    print(stat.defenseRate);
    print(stat.criticalRate);
    print(stat.dodgeRate);
    print(level);
    print(exp);
    print(acquiredPhase);
  }
}

/// ---------- NEW: non-mutating computed stats for UI ----------
extension CharacterComputed on Character {
  /// Returns the final combat stats without mutating the base `stat`.
  /// Includes level-ups, equipped items, and acquired phase scaling.
  Stat get effectiveStat {
    // Start from base
    final base = Stat(
      hp: stat.hp,
      attack: stat.attack,
      defense: stat.defense,
      defenseRate: stat.defenseRate,
      criticalRate: stat.criticalRate,
      dodgeRate: stat.dodgeRate,
    );

    // 1) Level-up flat bonuses
    double hpBonus = 0, atkBonus = 0, defBonus = 0;
    for (final u in levelUps) {
      hpBonus += u.hp;
      atkBonus += u.attack;
      defBonus += u.defense;
    }

    // 2) Equipped gear bonuses (scaled by level)
    double hpEquip = 0, atkEquip = 0, defEquip = 0;
    double defRateEquip = 0, critRateEquip = 0, dodgeRateEquip = 0;
    for (final e in equipped) {
      hpEquip += e.hpBoost * level;
      atkEquip += e.attackBoost * level;
      defEquip += e.defenseBoost * level;
      defRateEquip += e.defenseRateBoost * level;
      critRateEquip += e.criticalRateBoost * level;
      dodgeRateEquip += e.dodgeRateBoost * level;
    }

    // 3) Phase multiplier: phase1=1.0x, phase2=1.3x, phase3=2.6x, ...
    final double phaseMult = max(1.0, (acquiredPhase - 1) * 1.3);

    final combined = Stat(
      hp: (base.hp + hpBonus + hpEquip) * phaseMult,
      attack: (base.attack + atkBonus + atkEquip) * phaseMult,
      defense: (base.defense + defBonus + defEquip) * phaseMult,
      defenseRate: (base.defenseRate + defRateEquip),
      criticalRate: (base.criticalRate + critRateEquip),
      dodgeRate: (base.dodgeRate + dodgeRateEquip),
    );

    // Clamp rates to sane bounds (convert num -> double)
    combined.defenseRate =
        combined.defenseRate.clamp(0.0, 0.95).toDouble();
    combined.criticalRate =
        combined.criticalRate.clamp(0.0, 0.95).toDouble();
    combined.dodgeRate =
        combined.dodgeRate.clamp(0.0, 0.95).toDouble();

    return combined;
  }

  int get requiredExp => Character.calcReqExp(level);

  // Add these methods inside class Character
  bool canEquipMore() => equipped.length < GameRules.maxEquipmentPerCharacter;

  bool tryEquip(Equipment item) {
    if (!canEquipMore()) return false;
    equipped.add(item);
    return true;
  }

}
