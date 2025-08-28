import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:flutter_project/screens/home/home_screen.dart';   // ⬅️ new path
import 'package:flutter_project/services/notification_service.dart';

import 'package:flutter_project/data/game_repository.dart';
import 'package:flutter_project/data/game_data.dart';
import 'package:flutter_project/actors/player.dart';
import 'package:flutter_project/util/names.dart';

import 'actors/adventure.dart';
import 'actors/character.dart';
import 'actors/enemy.dart';
import 'actors/equipment.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.I.init();

  // Debug helper: wipe save on boot (keep commented unless needed)
  if (kDebugMode) {
     //await GameRepository.I.deleteSave();
     //debugPrint('DEBUG: save file deleted before app start');
  }

  // Load existing save; if none, create a default fresh game
  GameData game = await _loadOrCreateGame();

  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: HomeScreen(game: game),
    ),
  );
}

Future<GameData> _loadOrCreateGame() async {
  final loaded = await GameRepository.I.load(); // returns GameData? (null if no save)
  if (loaded != null) return loaded;

  // --- Default fresh state (adjust as you like) ---
  var player = Player(seed: generateCharacterName(), points: 0, golds: 5, phase: 1);

  if(kDebugMode) {
    player = Player(seed: "Debug", points: 0, golds: 1000, phase: 1);
  }

  final game = GameData(
    // schemaVersion defaults to 1 in your model
    player: player,
    adventures: <Adventure>[
      TodoAdventure(name: "Example Todo", todoList: [
        Todo(content: "Open your desk", expected: 5, uncertainty: 1),
        Todo(content: "Open the app", expected: 5, uncertainty: 1),
        Todo(content: "Start focusing", expected: 5, uncertainty: 1),
      ], maxRestLimit: 5),
      FocusAdventure(name: "Example Focus", focusTime: 5, restTime: 1),
    ], // keep empty or seed with one
    inventory: <Equipment>[],
    characters: <Character>[
      Character.luckyBoxCharacter(1),
    ],
    enemies: <Enemy>[],
    encounters: const [],
    lastEnemyTickIso: null,
  );

  // Persist the initial state immediately so subsequent loads work
  await GameRepository.I.save(game, immediate: true);
  return game;
}
