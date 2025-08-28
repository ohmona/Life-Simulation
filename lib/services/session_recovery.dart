import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_project/actors/adventure.dart';
import 'package:flutter_project/screens/timer_screen.dart';
import 'package:flutter_project/screens/exploration_screen.dart';

class SessionRecovery {
  static const String _activeKey = 'active_session';

  static Future<void> resumeIfAny(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_activeKey);
    if (raw == null) return;

    final m = jsonDecode(raw) as Map<String, dynamic>;
    final type = m['type'] as String? ?? '';
    if (type == 'focus') {
      final name = m['adventureName'] as String? ?? 'Focus';
      final focusTarget = (m['focusTarget'] as int? ?? 25 * 60) ~/ 60;
      final restTarget  = (m['restTarget'] as int? ?? 5 * 60) ~/ 60;

      final adv = FocusAdventure(
        name: name,
        focusTime: focusTarget,
        restTime: restTarget,
      );

      // Replace current route so users land in the session immediately
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => TimerScreen(adventure: adv),
      ));
      return;
    }

    if (type == 'todo') {
      final name = m['adventureName'] as String? ?? 'Todo';
      final restLimitSecs = m['restLimitSecs'] as int? ?? 10 * 60;
      final todosRaw = (m['todos'] as List?) ?? const [];
      final todos = todosRaw.map((e) {
        final map = e as Map;
        return Todo(
          content: map['content'] as String,
          expected: (map['expected'] as num).toInt(),
          uncertainty: (map['uncertainty'] as num).toDouble(),
        );
      }).toList();

      final adv = TodoAdventure(
        name: name,
        todoList: todos,
        maxRestLimit: restLimitSecs ~/ 60,
      );

      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ExplorationScreen(todoAdventure: adv),
      ));
    }
  }
}
