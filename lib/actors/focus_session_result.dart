// lib/models/focus_session_result.dart
class FocusSessionResult {
  FocusSessionResult({
    required this.adventureName,
    required this.startedAt,
    required this.endedAt,
    required this.focusSeconds,
    required this.restSeconds,
    required this.focusOvershootSeconds,
    required this.restOvershootSeconds,
    required this.cyclesCompleted,
  });

  final String adventureName;
  final DateTime startedAt;
  final DateTime endedAt;

  final int focusSeconds;          // sum of on-time focus seconds
  final int restSeconds;           // sum of on-time rest seconds
  final int focusOvershootSeconds; // focus beyond target
  final int restOvershootSeconds;  // rest beyond limit
  final int cyclesCompleted;       // number of focus->rest completions

  int get focusedMinutes => focusSeconds ~/ 60;

  Map<String, dynamic> toJson() => {
    'adventureName': adventureName,
    'startedAt': startedAt.toIso8601String(),
    'endedAt': endedAt.toIso8601String(),
    'focusSeconds': focusSeconds,
    'restSeconds': restSeconds,
    'focusOvershootSeconds': focusOvershootSeconds,
    'restOvershootSeconds': restOvershootSeconds,
    'cyclesCompleted': cyclesCompleted,
  };
}
