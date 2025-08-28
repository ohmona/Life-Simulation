import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_project/actors/character.dart';
import 'package:flutter_project/actors/equipment.dart';
import 'package:flutter_project/data/game_rules.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../util/release_character_dialog.dart';
import 'game_data.dart';

/// Keep this repository dumb: it only mutates the lists you pass in.
class GameRepository {
  static final GameRepository I = GameRepository._();

  GameRepository._();

  static const _saveKey = 'game_save';

  Future<GameData?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_saveKey);
    if (raw == null) return null;
    return GameData.fromJson(jsonDecode(raw));
  }

  Future<void> save(GameData game, {bool immediate = false}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_saveKey, jsonEncode(game.toJson()));
  }

  Future<void> deleteSave() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_saveKey);
  }

  /// Call when a character drops (e.g., Lucky Box).
  /// If party is full, it asks which to release. Returns true if kept.
  // Character drop (Lucky Box, Shop, rewards)
  Future<bool> addCharacterDrop(BuildContext context, GameData game, Character incoming) async {
    // Fast path: free slot
    if (!game.isPartyFull) {
      final ok = game.tryAddCharacter(incoming);
      if (ok) {
        _toast(context, '${incoming.name} joined!');
        await save(game);
      }
      return ok;
    }

    // Full -> modal to release one
    final toRelease = await showReleaseCharacterDialog(
      context: context,
      current: List<Character>.from(game.characters),
      incoming: incoming,
    );

    if (toRelease == null) {
      _toast(context, 'Recruitment cancelled. ${incoming.name} left.');
      return false;
    }

    final idx = game.characters.indexOf(toRelease);
    if (idx < 0) {
      _warn(context, 'Could not release the selected character.');
      return false;
    }

    final releasedName = game.characters[idx].name;
    // (Optional) move released equipment to inventory here (and handle overflow)
    game.characters[idx] = incoming;
    _toast(context, 'Released $releasedName. ${incoming.name} joined!');
    await save(game);
    return true;
  }

  /// Equipment drop. Discards with warning if inventory is full.
  Future<bool> addEquipmentDrop(
      BuildContext context, GameData game, Equipment item) async {
    if (game.inventory.length >= GameRules.maxInventoryEquipments) {
      _warn(context,
          'Inventory full (${GameRules.maxInventoryEquipments}). ${item.name} vanished.');
      return false;
    }
    game.inventory.add(item);
    _toast(context, '${item.name} added to inventory.');
    await save(game);
    return true;
  }

  /// Equip from inventory onto a character (enforces per-char limit = 5).
  Future<bool> tryEquipOnCharacter(
      BuildContext context, GameData game, Character c, Equipment item) async {
    if (!c.canEquipMore) {
      _warn(context,
          '${c.name} already has ${GameRules.maxEquipmentPerCharacter} items equipped.');
      return false;
    }
    if (!game.inventory.contains(item)) {
      _warn(context, 'Item not in inventory.');
      return false;
    }
    final ok = c.tryEquip(item);
    if (!ok) {
      _warn(context, 'Could not equip ${item.name}.');
      return false;
    }
    game.inventory.remove(item);
    _toast(context, 'Equipped ${item.name} to ${c.name}.');
    await save(game);
    return true;
  }

  // --- UI helpers (stay private to repo) ---
  void _toast(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _warn(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
  }
}
