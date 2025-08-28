class TodoTaskResult {
  TodoTaskResult({
    required this.content,
    required this.expectedMinutes,
    required this.uncertainty,
    required this.workSeconds,
  });

  final String content;
  final int expectedMinutes;
  final double uncertainty;
  final int workSeconds;

  Map<String, dynamic> toJson() => {
    'content': content,
    'expectedMinutes': expectedMinutes,
    'uncertainty': uncertainty,
    'workSeconds': workSeconds,
  };
}
