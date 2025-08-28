import 'todo_task_result.dart';

class TodoSessionResult {
  TodoSessionResult({
    required this.adventureName,
    required this.startedAt,
    required this.endedAt,
    required this.totalWorkSeconds,
    required this.restOvershootSeconds,
    required this.tasks,
  });

  final String adventureName;
  final DateTime startedAt;
  final DateTime endedAt;
  final int totalWorkSeconds;
  final int restOvershootSeconds;
  final List<TodoTaskResult> tasks;

  int get workedMinutes => totalWorkSeconds ~/ 60;

  Map<String, dynamic> toJson() => {
    'adventureName': adventureName,
    'startedAt': startedAt.toIso8601String(),
    'endedAt': endedAt.toIso8601String(),
    'totalWorkSeconds': totalWorkSeconds,
    'restOvershootSeconds': restOvershootSeconds,
    'tasks': tasks.map((t) => t.toJson()).toList(),
  };
}
