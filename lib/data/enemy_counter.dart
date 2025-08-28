// lib/data/enemy_encounter.dart
import 'dart:convert';
import 'package:flutter_project/actors/enemy.dart';

import '../actors/actor.dart';

enum SpawnCadence { daily, weekly, monthly }

class EnemyEncounter {
  EnemyEncounter({
    required this.enemy,
    required this.cadence,
    required this.dueAt,       // local time
    required this.penaltyPts,  // direct points lost if overdue
    this.defeated = false,
    this.appliedPenalty = false,
  });

  final Enemy enemy;
  final SpawnCadence cadence;
  DateTime dueAt;
  int penaltyPts;
  bool defeated;
  bool appliedPenalty;

  bool get isOverdue => !defeated && DateTime.now().isAfter(dueAt);

  Map<String, dynamic> toJson() => {
    'enemy': _enemyToJson(enemy),
    'cadence': cadence.name,
    'dueAt': dueAt.toIso8601String(),
    'penaltyPts': penaltyPts,
    'defeated': defeated,
    'appliedPenalty': appliedPenalty,
  };

  static EnemyEncounter fromJson(Map<String, dynamic> j) => EnemyEncounter(
    enemy: _enemyFromJson(j['enemy'] as Map<String, dynamic>),
    cadence: SpawnCadence.values.firstWhere((e) => e.name == j['cadence']),
    dueAt: DateTime.parse(j['dueAt']),
    penaltyPts: (j['penaltyPts'] as num).toInt(),
    defeated: j['defeated'] as bool,
    appliedPenalty: j['appliedPenalty'] as bool? ?? false,
  );
}

// --- very small (de)serializer for your Enemy model ---
Map<String, dynamic> _enemyToJson(Enemy e) => {
  'name': e.name,
  'stat': {
    'hp': e.stat.hp,
    'attack': e.stat.attack,
    'defense': e.stat.defense,
    'defenseRate': e.stat.defenseRate,
    'criticalRate': e.stat.criticalRate,
    'dodgeRate': e.stat.dodgeRate,
  }
};

Enemy _enemyFromJson(Map<String, dynamic> j) => Enemy(
  name: j['name'] as String,
  stat: Stat(
    hp: (j['stat']['hp'] as num).toDouble(),
    attack: (j['stat']['attack'] as num).toDouble(),
    defense: (j['stat']['defense'] as num).toDouble(),
    defenseRate: (j['stat']['defenseRate'] as num).toDouble(),
    criticalRate: (j['stat']['criticalRate'] as num).toDouble(),
    dodgeRate: (j['stat']['dodgeRate'] as num).toDouble(),
  ),
);
