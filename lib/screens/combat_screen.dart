import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_project/actors/actor.dart';
import 'package:flutter_project/util/random.dart';

import '../actors/character.dart';
import '../actors/enemy.dart';

class CombatEvent {
  CombatEvent(
      {required this.subject,
      required this.object,
      required this.event,
      required this.result});

  String subject, object;
  double event, result;
}

class CombatScreen extends StatefulWidget {
  const CombatScreen(
      {Key? key, required this.characters, required this.enemies})
      : super(key: key);

  final List<Character> characters;
  final List<Enemy> enemies;

  @override
  State<CombatScreen> createState() => _CombatScreenState();
}

class _CombatScreenState extends State<CombatScreen> {
  List<Character> characters = [];
  List<Enemy> enemies = [];
  List<String> actors = [];
  List<CombatEvent> events = [];
  late bool bWon;

  bool combatLoop() {
    actors = [
      for (var char in characters) char.name,
      for (var en in enemies) en.name,
    ];

    actors.shuffle();

    for (var name in actors) {
      if (isCharacter(name)) {
        double enemyHp = enemies[0].stat.hp;
        double characterAttack =
            characters[getCharacterIndexByName(name)].stat.attack;

        if (chance(
            characters[getCharacterIndexByName(name)].stat.criticalRate)) {
          characterAttack *= 3;
        }

        double defense = randomWithExpectation(enemies[0].stat.defenseRate) *
            enemies[0].stat.defense;

        if (chance(enemies[0].stat.dodgeRate)) {
          characterAttack = 0;
        }

        characterAttack -= defense;
        characterAttack = max(characterAttack, 0);
        enemyHp -= characterAttack;

        enemies[0].stat.hp = enemyHp;
        events.add(CombatEvent(
            subject: name,
            object: enemies[0].name,
            event: characterAttack,
            result: enemyHp));

        if (enemyHp <= 0) {
          enemies.removeAt(0);
          if (enemies.isEmpty) {
            bWon = true;
            return true;
          }
        }
      }
      if (isEnemy(name)) {
        double characterHp = characters[0].stat.hp;
        double enemyAttack = enemies[getEnemyIndexByName(name)].stat.attack;

        if (chance(enemies[getEnemyIndexByName(name)].stat.criticalRate)) {
          enemyAttack *= 3;
        }

        double defense = randomWithExpectation(characters[0].stat.defenseRate) *
            characters[0].stat.defense;

        if (chance(characters[0].stat.dodgeRate)) {
          enemyAttack = 0;
        }

        enemyAttack -= defense;
        enemyAttack = max(enemyAttack, 0);
        characterHp -= enemyAttack;

        characters[0].stat.hp = characterHp;
        events.add(CombatEvent(
            subject: name,
            object: characters[0].name,
            event: enemyAttack,
            result: characterHp));

        if (characterHp <= 0) {
          characters.removeAt(0);
          if (characters.isEmpty) {
            bWon = false;
            return true;
          }
        }
      }
    }
    return false;
  }

  bool isCharacter(String name) {
    for (var char in characters) {
      if (char.name == name) return true;
    }
    return false;
  }

  int getCharacterIndexByName(String name) {
    for (var char in characters) {
      if (char.name == name) return characters.indexOf(char);
    }
    return -1;
  }

  bool isEnemy(String name) {
    for (var en in enemies) {
      if (en.name == name) return true;
    }
    return false;
  }

  int getEnemyIndexByName(String name) {
    for (var en in enemies) {
      if (en.name == name) return enemies.indexOf(en);
    }
    return -1;
  }

  @override
  void initState() {
    super.initState();

    for (var c in widget.characters) {
      var char = Character(
          name: c.name,
          level: c.level,
          exp: c.exp,
          stat: Stat(
            hp: c.stat.hp,
            attack: c.stat.attack,
            defense: c.stat.defense,
            defenseRate: c.stat.defenseRate,
            criticalRate: c.stat.criticalRate,
            dodgeRate: c.stat.dodgeRate,
          ),
          equipmentList: c.equipmentList,
          levelUps: c.levelUps,
          acquiredPhase: c.acquiredPhase);
      char.applyEquipment();
      char.applyLevelUp();
      char.applyAcquiredPhase();
      characters.add(char);
    }
    for (var e in widget.enemies) {
      enemies.add(Enemy(
        name: e.name,
        stat: Stat(
          hp: e.stat.hp,
          attack: e.stat.attack,
          defense: e.stat.defense,
          defenseRate: e.stat.defenseRate,
          criticalRate: e.stat.criticalRate,
          dodgeRate: e.stat.dodgeRate,
        ),
      ));
    }

    while (true) {
      if (combatLoop()) break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Combat"),
      ),
      body: ListView(
        children: [
          const Text("ur fighting"),
          for (var event in events)
            Text(
                "${event.subject} attacked ${event.object} causing ${event.event.toInt()} damage! ${event.object} now has ${event.result.toInt()} HP"),
          TextButton(
            onPressed: () {
              Navigator.pop(context, bWon);
            },
            child: const Text("exit"),
          ),
        ],
      ),
    );
  }
}
