import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_project/data/game_data.dart';
import 'package:flutter_project/data/game_repository.dart';
import 'package:flutter_project/actors/player.dart';
import 'package:flutter_project/actors/adventure.dart';
import 'package:flutter_project/actors/character.dart';
import 'package:flutter_project/data/enemy_counter.dart';
import 'package:flutter_project/util/random.dart';

import '../../actors/enemy.dart';
import '../../actors/equipment.dart';
import '../../services/enemy_director.dart';

class HomeController extends ChangeNotifier {
  HomeController({ required GameData game, GameRepository? repository })
      : _game = game,
        _repo = repository ?? GameRepository.I {
    // Keep EnemyDirector's clock in sync with saved game
    EnemyDirector.I.lastTick =
    _game.lastEnemyTickIso != null ? DateTime.parse(_game.lastEnemyTickIso!) : null;
  }

  final GameRepository _repo;
  GameData _game;

  GameData get game => _game;
  Player get player => _game.player;
  List<Adventure> get adventures => _game.adventures;
  List<EnemyEncounter> get encounters => _game.encounters;

  // ---------- Persistence helpers ----------
  Future<void> save({bool immediate = false}) async {
    await _repo.save(_game, immediate: immediate);
  }

  // --------- Game math & helpers (migrated from old HomeScreen) ---------
  int calcPointWeight(int phase) => pow(phase, 17 / 10).toInt();
  int calcPhase(int points) => pow(points, 10 / 38).toInt();

  void onPhaseUpgrade() {/* hook for SFX */}

  void addPlayerPoint(double absHours) {
    final int weightedGain = (absHours * calcPointWeight(player.phase)).toInt();
    if (weightedGain <= 0) return;
    player.points += weightedGain;

    final newPhase = calcPhase(player.points);
    if (newPhase > player.phase) {
      onPhaseUpgrade();
      player.phase = newPhase;
    }
    save();
    notifyListeners();
  }

  void addCharacterExp(int points) {
    for (int i = 0; i < _game.characters.length; i++) {
      final c = _game.characters[i];
      if (c.level < 30) {
        c.exp += points;
        while (true) {
          final req = Character.calcReqExp(c.level);
          if (c.exp >= req) {
            c.exp -= req;
            c.level += 1;
            c.levelUps.add(
              LevelUp(
                hp: randomInt(28, 33).toDouble(),
                attack: randomInt(4, 7).toDouble(),
                defense: randomInt(4, 7).toDouble(),
              ),
            );
            if (c.level == 30) {
              c.exp = 0;
            }
          } else {
            break;
          }
        }
      }
    }
    save();
    notifyListeners();
  }

  // Convenience: add direct (unweighted) points, keep phase in sync.
  void addDirectPoints(int pts, {bool saveNow = false}) {
    if (pts == 0) return;
    _game.player.points += pts;
    final newPhase = calcPhase(_game.player.points);
    if (newPhase > _game.player.phase) {
      _game.player.phase = newPhase;
    }
    save(immediate: saveNow);
    notifyListeners();
  }

  // Inventory helpers
  void removeFromInventory(Equipment eq, {bool saveNow = false}) {
    _game.inventory.remove(eq);
    save(immediate: saveNow);
    notifyListeners();
  }

  // Adventures API
  void addAdventure(Adventure adv, {bool saveNow = false}) {
    _game.adventures.add(adv);
    save(immediate: saveNow);
    notifyListeners();
  }

  void removeAdventureAt(int index, {bool saveNow = false}) {
    if (index < 0 || index >= _game.adventures.length) return;
    _game.adventures.removeAt(index);
    save(immediate: saveNow);
    notifyListeners();
  }

  // Example: modify points safely
  void addPoints(int delta, {bool saveNow = false}) {
    _game.player.points += delta;
    save(immediate: saveNow);
    notifyListeners();
  }

  void addGolds(int delta, {bool saveNow = false}) {
    _game.player.golds += delta;
    save(immediate: saveNow);
    notifyListeners();
  }


  void updatePlayer(void Function(Player) mutate, {bool saveNow = false}) {
    mutate(_game.player);
    save(immediate: saveNow);
    notifyListeners();
  }

// Lucky box helpers
  void addEquipment(Equipment e, {bool saveNow = false}) {
    _game.inventory.add(e);
    save(immediate: saveNow);
    notifyListeners();
  }

  void addCharacter(Character c, {bool saveNow = false}) {
    _game.characters.add(c);
    save(immediate: saveNow);
    notifyListeners();
  }
  bool equipToCharacter({required Character character, required Equipment eq, bool saveNow = false}) {
    final removed = _game.inventory.remove(eq);
    if (!removed) return false;
    character.equipped.add(eq);
    save(immediate: saveNow);
    notifyListeners();
    return true;
  }

  /// Move an item from character.equipped → inventory
  bool unequipFromCharacter({required Character character, required Equipment eq, bool saveNow = false}) {
    final removed = character.equipped.remove(eq);
    if (!removed) return false;
    _game.inventory.add(eq);
    save(immediate: saveNow);
    notifyListeners();
    return true;
  }

  /// Sell an inventory item for +1 gold (removes it)
  bool sellInventoryEquipment(Equipment eq, {bool saveNow = false}) {
    final removed = _game.inventory.remove(eq);
    if (!removed) return false;
    _game.player.golds += 1;
    save(immediate: saveNow);
    notifyListeners();
    return true;
  }

  /// Sell an equipped item for +1 gold (removes from character, does NOT return to inventory)
  bool sellEquippedEquipment({required Character character, required Equipment eq, bool saveNow = false}) {
    final removed = character.equipped.remove(eq);
    if (!removed) return false;
    _game.player.golds += 1;
    save(immediate: saveNow);
    notifyListeners();
    return true;
  }

  /// DEBUG: spawn a dummy encounter due in [dueIn] (default: 1 minute).
  /// Uses the first enemy template from game.enemies. If none exist, no-op.

  bool spawnDummyEncounter({
    Duration? dueIn,
    SpawnCadence cadence = SpawnCadence.daily,
  }) {
    assert(kDebugMode, 'spawnDummyEncounter is for debug builds only');

    // Always get an enemy: use existing or generate a fresh one
    final enemy = _game.enemies.isNotEmpty
        ? _game.enemies.first
        : Enemy.generateEnemy(_game, EnemyDifficulty.easy);

    // If there were no enemies stored, remember this one so future spawns work too
    if (_game.enemies.isEmpty) {
      _game.enemies.add(enemy);
    }

    final encounter = EnemyEncounter(
      enemy: enemy,
      cadence: cadence,
      dueAt: DateTime.now().add(dueIn ?? const Duration(minutes: 1)),
      penaltyPts: 10,          // required by your model
      defeated: false,
      appliedPenalty: false,
    );

    _game.encounters.add(encounter);
    _game.lastEnemyTickIso = EnemyDirector.I.lastTick?.toIso8601String();
    save(immediate: true);
    notifyListeners();
    return true;
  }



  Future<void> tickEncounters({bool saveNow = false}) async {
    final updated = await EnemyDirector.I.tickGame(
      game: _game,
      existing: _game.encounters,
    );

    _game.encounters
      ..clear()
      ..addAll(updated);

    _game.lastEnemyTickIso = EnemyDirector.I.lastTick?.toIso8601String();
    await save(immediate: saveNow);
    notifyListeners();
  }


}
