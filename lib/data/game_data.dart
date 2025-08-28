// lib/data/game_data.dart
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_project/actors/adventure.dart';
import 'package:flutter_project/actors/character.dart';
import 'package:flutter_project/actors/equipment.dart';
import 'package:flutter_project/actors/enemy.dart';
import 'package:flutter_project/actors/player.dart';
import 'package:flutter_project/actors/actor.dart';

import 'enemy_counter.dart';
import 'game_rules.dart'; // for Stat

/// Versioned root object persisted to disk.
class GameData {
  final int schemaVersion;
  final Player player;
  late final List<Adventure> adventures;
  final List<Equipment> inventory;
  final List<Character> characters;
  final List<Enemy> enemies;
  List<EnemyEncounter> encounters;
  String? lastEnemyTickIso;

  GameData({
    this.schemaVersion = 1,
    required this.player,
    required this.adventures,
    required this.inventory,
    required this.characters,
    required this.enemies,
    this.encounters = const [],
    this.lastEnemyTickIso,
  });

  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'player': _playerToJson(player),
    'adventures': adventures.map(_advToJson).toList(),
    'inventory': inventory.map(_equipToJson).toList(),
    'characters': characters.map(_charToJson).toList(),
    'enemies': enemies.map(_enemyToJson).toList(),
    'encounters': encounters.map((e) => e.toJson()).toList(),
    'lastEnemyTickIso': lastEnemyTickIso,
  };

  static GameData fromJson(Map<String, dynamic> m) {
    final ver = (m['schemaVersion'] as int?) ?? 1;

    final playerRaw = (m['player'] as Map?)?.cast<String, dynamic>() ?? {};
    final advsRaw = (m['adventures'] as List?) ?? const [];
    final invRaw  = (m['inventory'] as List?) ?? const [];
    final charsRaw= (m['characters'] as List?) ?? const [];
    final enemRaw = (m['enemies'] as List?) ?? const [];

    return GameData(
      schemaVersion: ver,
      player: _playerFromJson(playerRaw),
      adventures: advsRaw
          .map((e) => _advFromJson((e as Map).cast<String, dynamic>()))
          .toList(),
      inventory: invRaw
          .map((e) => _equipFromJson((e as Map).cast<String, dynamic>()))
          .toList(),
      characters: charsRaw
          .map((e) => _charFromJson((e as Map).cast<String, dynamic>()))
          .toList(),
      enemies: enemRaw
          .map((e) => _enemyFromJson((e as Map).cast<String, dynamic>()))
          .toList(),
      encounters: (m['encounters'] as List? ?? [])
          .map((x) => EnemyEncounter.fromJson(x as Map<String, dynamic>))
          .toList(),
      lastEnemyTickIso: m['lastEnemyTickIso'] as String?,
    );
  }

  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());
  static GameData decode(String src) =>
      fromJson(jsonDecode(src) as Map<String, dynamic>);


  int get characterCount => characters.length;
  bool get isPartyFull => characterCount >= GameRules.maxCharacters;

  /// Returns true if added; false if blocked by limit.
  bool tryAddCharacter(Character c) {
    if (isPartyFull) {
      if (kDebugMode) {
        debugPrint('[SAFE] Blocked addCharacter: party full ($characterCount/${GameRules.maxCharacters})');
      }
      return false;
    }
    characters.add(c);
    if (kDebugMode) {
      debugPrint('[SAFE] Character added: ${c.name} -> $characterCount/${GameRules.maxCharacters}');
    }
    return true;
  }


  int get inventoryCount => inventory.length;
  bool get isInventoryFull => inventoryCount >= GameRules.maxInventoryEquipments;

  /// Returns true if added; false if full.
  bool tryAddEquipment(Equipment item) {
    if (isInventoryFull) {
      debugPrint('[SAFE] Blocked addEquipment: inventory full '
          '($inventoryCount/${GameRules.maxInventoryEquipments})');
      return false;
    }
    inventory.add(item);
    return true;
  }

}

/* ----------------- Adapters (no changes to your models needed) ----------------- */

// Adventures (polymorphic)
Map<String, dynamic> _advToJson(Adventure a) {
  if (a is FocusAdventure) {
    return {
      'type': 'focus',
      'name': a.name,
      'bPassive': a.bPassive,
      'focusTime': a.focusTime,
      'restTime': a.restTime,
    };
  }
  if (a is TodoAdventure) {
    return {
      'type': 'todo',
      'name': a.name,
      'bPassive': a.bPassive,
      'maxRestLimit': a.maxRestLimit,
      'todoList': a.todoList.map(_todoToJson).toList(),
      // expectedTime / uncertainty are derived, so we don't need to store them
    };
  }
  return {'type': 'base', 'name': a.name, 'bPassive': a.bPassive};
}

Adventure _advFromJson(Map<String, dynamic> m) {
  final type = (m['type'] as String?) ?? 'base';
  if (type == 'focus') {
    return FocusAdventure(
      name: m['name'] as String,
      bPassive: (m['bPassive'] as bool?) ?? true,
      focusTime: (m['focusTime'] as num).toInt(),
      restTime: (m['restTime'] as num).toInt(),
    );
  }
  if (type == 'todo') {
    final todos = ((m['todoList'] as List?) ?? const [])
        .map((e) => _todoFromJson((e as Map).cast<String, dynamic>()))
        .toList();
    return TodoAdventure(
      name: m['name'] as String,
      bPassive: (m['bPassive'] as bool?) ?? false,
      todoList: todos,
      maxRestLimit: (m['maxRestLimit'] as num).toInt(),
    );
  }
  // fallback to a tiny default focus adventure if unknown
  return FocusAdventure(name: m['name'] as String, focusTime: 5, restTime: 5);
}

// Todo
Map<String, dynamic> _todoToJson(Todo t) => {
  'content': t.content,
  'expected': t.expected,
  'uncertainty': t.uncertainty,
};

Todo _todoFromJson(Map<String, dynamic> m) => Todo(
  content: m['content'] as String,
  expected: (m['expected'] as num).toInt(),
  uncertainty: (m['uncertainty'] as num).toDouble(),
);

// Equipment
Map<String, dynamic> _equipToJson(Equipment e) => {
  'name': e.name,
  'hpBoost': e.hpBoost,
  'attackBoost': e.attackBoost,
  'defenseBoost': e.defenseBoost,
  'defenseRateBoost': e.defenseRateBoost,
  'criticalRateBoost': e.criticalRateBoost,
  'dodgeRateBoost': e.dodgeRateBoost,
};

Equipment _equipFromJson(Map<String, dynamic> m) => Equipment(
  name: (m['name'] as String?) ?? 'Unknown',
  hpBoost: (m['hpBoost'] as num?)?.toDouble() ?? 0,
  attackBoost: (m['attackBoost'] as num?)?.toDouble() ?? 0,
  defenseBoost: (m['defenseBoost'] as num?)?.toDouble() ?? 0,
  defenseRateBoost: (m['defenseRateBoost'] as num?)?.toDouble() ?? 0,
  criticalRateBoost: (m['criticalRateBoost'] as num?)?.toDouble() ?? 0,
  dodgeRateBoost: (m['dodgeRateBoost'] as num?)?.toDouble() ?? 0,
);

// Stat (from Actor)
Map<String, dynamic> _statToJson(Stat s) => {
  'hp': s.hp,
  'attack': s.attack,
  'defense': s.defense,
  'defenseRate': s.defenseRate,
  'criticalRate': s.criticalRate,
  'dodgeRate': s.dodgeRate,
};

Stat _statFromJson(Map<String, dynamic> m) => Stat(
  hp: (m['hp'] as num).toDouble(),
  attack: (m['attack'] as num).toDouble(),
  defense: (m['defense'] as num).toDouble(),
  defenseRate: (m['defenseRate'] as num).toDouble(),
  criticalRate: (m['criticalRate'] as num).toDouble(),
  dodgeRate: (m['dodgeRate'] as num).toDouble(),
);

// Character + LevelUp
Map<String, dynamic> _levelUpToJson(LevelUp l) => {
  'hp': l.hp,
  'attack': l.attack,
  'defense': l.defense,
};

LevelUp _levelUpFromJson(Map<String, dynamic> m) => LevelUp(
  hp: (m['hp'] as num).toDouble(),
  attack: (m['attack'] as num).toDouble(),
  defense: (m['defense'] as num).toDouble(),
);

Map<String, dynamic> _charToJson(Character c) => {
  'name': c.name,
  'level': c.level,
  'exp': c.exp,
  'acquiredPhase': c.acquiredPhase,
  'stat': _statToJson(c.stat),
  'equipmentList': c.equipmentList.map(_equipToJson).toList(),
  'levelUps': c.levelUps.map(_levelUpToJson).toList(),
  'equipped': c.equipped.map(_equipToJson).toList(),
};

Character _charFromJson(Map<String, dynamic> m) => Character(
  name: m['name'] as String,
  stat: _statFromJson((m['stat'] as Map).cast<String, dynamic>()),
  level: (m['level'] as num).toInt(),
  exp: (m['exp'] as num).toInt(),
  equipmentList: ((m['equipmentList'] as List?) ?? const [])
      .map((e) => _equipFromJson((e as Map).cast<String, dynamic>()))
      .toList(),
  levelUps: ((m['levelUps'] as List?) ?? const [])
      .map((e) => _levelUpFromJson((e as Map).cast<String, dynamic>()))
      .toList(),
  acquiredPhase: (m['acquiredPhase'] as num).toInt(),
  equipped: (m['equipped'] as List<dynamic>?)
      ?.map((x) => _equipFromJson(x as Map<String, dynamic>))
      .toList() ?? <Equipment>[],
);

// Enemy
Map<String, dynamic> _enemyToJson(Enemy e) => {
  'name': e.name,
  'stat': _statToJson(e.stat),
};

Enemy _enemyFromJson(Map<String, dynamic> m) => Enemy(
  name: m['name'] as String,
  stat: _statFromJson((m['stat'] as Map).cast<String, dynamic>()),
);

// Player
Map<String, dynamic> _playerToJson(Player p) => {
  'points': p.points,
  'golds': p.golds,
  'phase': p.phase,
  'seed': p.seed,  // NEW
};

Player _playerFromJson(Map<String, dynamic> m) => Player(
  points: (m['points'] as num?)?.toInt() ?? 0,
  golds: (m['golds'] as num?)?.toInt() ?? 0,
  phase: (m['phase'] as num?)?.toInt() ?? 1,
  seed: m['seed'] as String? ?? 'default-seed', // NEW
);