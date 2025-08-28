import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart'; // for kDebugMode

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_project/actors/adventure.dart';
import 'package:flutter_project/services/notification_service.dart';

import '../actors/todo_task_result.dart';
import '../actors/todo_session_result.dart';

class ExplorationScreen extends StatefulWidget {
  const ExplorationScreen({Key? key, required this.todoAdventure})
      : super(key: key);

  final TodoAdventure todoAdventure;

  @override
  State<ExplorationScreen> createState() => _ExplorationScreenState();
}

enum _Mode { idle, working, resting }

class _ExplorationScreenState extends State<ExplorationScreen>
    with WidgetsBindingObserver {
  // ----- session + phase -----
  _Mode _mode = _Mode.idle;
  DateTime _startedAt = DateTime.now();
  DateTime _phaseStartedAt = DateTime.now();

  // work / rest counters (seconds)
  int _workPhaseSecs = 0;
  int _restPhaseSecs = 0;

  // totals
  int _workedSecs = 0;
  int _restOvershootSecs = 0;

  // current & finished
  int? _currentIndex; // index into todoList
  final List<int> _finishedIdx = [];
  final Map<int, int> _taskWorkSeconds = {}; // idx -> seconds worked

  // tickers
  Timer? _uiTicker;
  Timer? _autosaveTick;

  // keys & ids
  String get _saveKey => 'todo_session:${widget.todoAdventure.name}';
  String get _activeKey => 'active_session';
  static const int _notifIdRestLimit = 9201;

  // convenience
  int get _restLimitSecs => widget.todoAdventure.maxRestLimit * 60;
  bool get _allDone => _finishedIdx.length == widget.todoAdventure.todoList.length;

  double _timeFactor = 1.0; // debug time multiplier

  int _elapsedSince(DateTime start) {
    final real = DateTime.now().difference(start).inSeconds;
    // multiply and floor to seconds
    final scaled = (real * _timeFactor).floor();
    return scaled < 0 ? 0 : scaled;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadOrFresh().then((_) {
      _startUiTicker();
      _startAutosave();
      _scheduleRestLimitNotificationIfNeeded();
      _markActive(); // ensure active marker exists
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _uiTicker?.cancel();
    _autosaveTick?.cancel();
    _persist();
    _cancelRestLimitNotification();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _persist();
      _cancelRestLimitNotification();
    } else if (state == AppLifecycleState.resumed) {
      _catchUpFromTimestamps();
      _scheduleRestLimitNotificationIfNeeded();
    }
  }

  // --------- timestamp engine ----------
  void _catchUpFromTimestamps() {
    final now = DateTime.now();
    final elapsed = _elapsedSince(_phaseStartedAt);


    if (_mode == _Mode.working) {
      _workPhaseSecs = elapsed;
    } else if (_mode == _Mode.resting) {
      _restPhaseSecs = elapsed;
    }

    setState(() {});
  }

  // --------- actions ----------
  void _startTask(int index) {
    // settle rest
    if (_mode == _Mode.resting) {
      final over = max(0, _restPhaseSecs - _restLimitSecs);
      _restOvershootSecs += over;
      _restPhaseSecs = 0;
    }

    _currentIndex = index;
    _mode = _Mode.working;
    _phaseStartedAt = DateTime.now();
    _workPhaseSecs = 0;

    _persist();
    _cancelRestLimitNotification(); // not resting anymore
    _markActive(); // keep active marker fresh
  }

  void _finishWork() {
    if (_mode != _Mode.working || _currentIndex == null) return;

    final idx = _currentIndex!;
    _taskWorkSeconds[idx] = (_taskWorkSeconds[idx] ?? 0) + _workPhaseSecs;
    _workedSecs += _workPhaseSecs;

    _finishedIdx.add(idx);
    _currentIndex = null;
    _workPhaseSecs = 0;

    // move to rest phase
    _mode = _Mode.resting;
    _phaseStartedAt = DateTime.now();
    _restPhaseSecs = 0;

    _persist();
    _scheduleRestLimitNotificationIfNeeded();
    setState(() {});
  }

  void _pickNextDuringRest(int index) {
    // settle rest
    if (_mode == _Mode.resting) {
      final over = max(0, _restPhaseSecs - _restLimitSecs);
      _restOvershootSecs += over;
      _restPhaseSecs = 0;
    }
    _startTask(index);
  }

  Future<void> _claimAndExit() async {
    // final settle if resting
    if (_mode == _Mode.resting) {
      final over = max(0, _restPhaseSecs - _restLimitSecs);
      _restOvershootSecs += over;
    }

    final tasks = <TodoTaskResult>[];
    for (var i = 0; i < widget.todoAdventure.todoList.length; i++) {
      if (_finishedIdx.contains(i)) {
        final t = widget.todoAdventure.todoList[i];
        tasks.add(TodoTaskResult(
          content: t.content,
          expectedMinutes: t.expected,
          uncertainty: t.uncertainty,
          workSeconds: _taskWorkSeconds[i] ?? 0,
        ));
      }
    }

    final result = TodoSessionResult(
      adventureName: widget.todoAdventure.name,
      startedAt: _startedAt,
      endedAt: DateTime.now(),
      totalWorkSeconds: _workedSecs,
      restOvershootSeconds: _restOvershootSecs,
      tasks: tasks,
    );

    await _clearPersisted();
    await _cancelRestLimitNotification();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_activeKey);

    _resetAllState();

    if (mounted) Navigator.pop(context, result);
  }

  Future<void> _giveUpAndExit() async {
    await _clearPersisted();
    await _cancelRestLimitNotification();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_activeKey);
    _resetAllState();
    if (mounted) Navigator.pop(context, null);
  }

  void _resetAllState() {
    _mode = _Mode.idle;

    _workPhaseSecs = 0;
    _restPhaseSecs = 0;

    _workedSecs = 0;
    _restOvershootSecs = 0;

    _currentIndex = null;
    _finishedIdx.clear();
    _taskWorkSeconds.clear();

    final now = DateTime.now();
    _startedAt = now;
    _phaseStartedAt = now;
  }


  // --------- UI tick & autosave ----------
  void _startUiTicker() {
    _uiTicker?.cancel();
    _uiTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        final elapsed = _elapsedSince(_phaseStartedAt);
        if (_mode == _Mode.working) {
          _workPhaseSecs = max(0, elapsed);
        } else if (_mode == _Mode.resting) {
          _restPhaseSecs = max(0, elapsed);
        }
      });
    });
  }

  void _startAutosave() {
    _autosaveTick?.cancel();
    _autosaveTick = Timer.periodic(const Duration(seconds: 5), (_) => _persist());
  }

  // --------- persistence ----------
  Future<void> _loadOrFresh() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_saveKey);
    if (raw == null) {
      _startedAt = DateTime.now();
      _phaseStartedAt = _startedAt;
      _mode = _Mode.idle;
      await _markActive();
      return;
    }

    final m = jsonDecode(raw) as Map<String, dynamic>;
    _mode = _Mode.values[(m['mode'] as int?) ?? 0];
    _startedAt =
        DateTime.tryParse(m['startedAt'] as String? ?? '') ?? DateTime.now();
    _phaseStartedAt =
        DateTime.tryParse(m['phaseStartedAt'] as String? ?? '') ?? DateTime.now();
    _workPhaseSecs = m['workPhaseSecs'] as int? ?? 0;
    _restPhaseSecs = m['restPhaseSecs'] as int? ?? 0;
    _workedSecs = m['workedSecs'] as int? ?? 0;
    _restOvershootSecs = m['restOvershootSecs'] as int? ?? 0;
    _currentIndex = m['currentIndex'] as int?;
    _finishedIdx
      ..clear()
      ..addAll(List<int>.from(m['finishedIdx'] as List? ?? const []));
    _taskWorkSeconds
      ..clear()
      ..addAll((m['taskWorkSeconds'] as Map? ?? const {})
          .map((k, v) => MapEntry(int.parse(k as String), v as int)));

    await _markActive();
    _catchUpFromTimestamps();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    final data = {
      'mode': _mode.index,
      'startedAt': _startedAt.toIso8601String(),
      'phaseStartedAt': _phaseStartedAt.toIso8601String(),
      'workPhaseSecs': _workPhaseSecs,
      'restPhaseSecs': _restPhaseSecs,
      'workedSecs': _workedSecs,
      'restOvershootSecs': _restOvershootSecs,
      'currentIndex': _currentIndex,
      'finishedIdx': _finishedIdx,
      'taskWorkSeconds':
      _taskWorkSeconds.map((k, v) => MapEntry(k.toString(), v)),
      'adventureName': widget.todoAdventure.name,
      'restLimitSecs': _restLimitSecs,
    };
    await prefs.setString(_saveKey, jsonEncode(data));
  }

  Future<void> _clearPersisted() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_saveKey);
  }

  // Active session marker (for auto-resume) — we also store a snapshot of todos
  Future<void> _markActive() async {
    final prefs = await SharedPreferences.getInstance();
    final todos = widget.todoAdventure.todoList
        .map((t) => {
      'content': t.content,
      'expected': t.expected,
      'uncertainty': t.uncertainty,
    })
        .toList();
    await prefs.setString(
      _activeKey,
      jsonEncode({
        'type': 'todo',
        'adventureName': widget.todoAdventure.name,
        'restLimitSecs': _restLimitSecs,
        'todos': todos,
      }),
    );
  }

  // --------- notifications (Android only) ----------
  Future<void> _scheduleRestLimitNotificationIfNeeded() async {
    if (_mode != _Mode.resting) return;
    final elapsed = _elapsedSince(_phaseStartedAt);
    final remaining = max(1, _restLimitSecs - elapsed);
    final scheduleAfter = kDebugMode ? (remaining / _timeFactor) : remaining.toDouble();
    await NotificationService.I.scheduleAfter(
      after: Duration(seconds: scheduleAfter.ceil()),
      title: 'Rest limit reached',
      body: 'Pick your next task.',
      id: _notifIdRestLimit,
    );
  }

  Future<void> _cancelRestLimitNotification() =>
      NotificationService.I.cancel(_notifIdRestLimit);

  // --------- UI helpers ----------
  String _fmt(int secs) {
    final m = secs ~/ 60, s = secs % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async => false, // block back
      child: Scaffold(
        appBar: AppBar(
          title: Text('Active: ${widget.todoAdventure.name}'),
          automaticallyImplyLeading: false,
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_mode == _Mode.idle)
              Text('Select your next task',
                  style: Theme.of(context).textTheme.titleLarge),
            if (_mode == _Mode.working)
              Text(
                  'Working on: ${widget.todoAdventure.todoList[_currentIndex!].content}',
                  style: Theme.of(context).textTheme.titleLarge),
            if (_mode == _Mode.resting)
              Text('Resting…', style: Theme.of(context).textTheme.titleLarge),

            const SizedBox(height: 12),
            Row(
              children: [
                const Text('Focused total: '),
                Text('${_workedSecs ~/ 60} min (+${_workedSecs % 60}s)'),
                const Spacer(),
                const Text('Rest overshoot: '),
                Text(
                    '${_restOvershootSecs ~/ 60} min (+${_restOvershootSecs % 60}s)'),
              ],
            ),

            const Divider(height: 24),

            if (_mode == _Mode.working) ...[
              Row(
                children: [
                  const Text('This task elapsed: '),
                  Text(_fmt(_workPhaseSecs)),
                  const Spacer(),
                  const Text('Expected: '),
                  Text(
                      '${widget.todoAdventure.todoList[_currentIndex!].expected} min'),
                ],
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _finishWork,
                child: const Text('Done'),
              ),
            ],

            if (_mode == _Mode.resting) ...[
              Row(
                children: [
                  const Text('Rest elapsed: '),
                  Text(_fmt(_restPhaseSecs)),
                  const Spacer(),
                  const Text('Limit: '),
                  Text(_fmt(_restLimitSecs)),
                ],
              ),
              if (_restPhaseSecs > _restLimitSecs) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded, size: 18),
                    const SizedBox(width: 6),
                    Text(
                      'Overshoot: ${_fmt(_restPhaseSecs - _restLimitSecs)}',
                      style:
                      TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              const Text('Pick your next task to end rest:'),
            ],

            if (_mode != _Mode.working)
              ...List.generate(widget.todoAdventure.todoList.length, (i) => i)
                  .where((i) => !_finishedIdx.contains(i))
                  .map((i) => _taskTile(i))
                  .toList(),

            const SizedBox(height: 24),

            if (_mode == _Mode.resting || _allDone) ...[
              TextButton(
                onPressed: _claimAndExit,
                child: const Text('Claim and exit'),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (_) => AlertDialog(
                        title: const Text('Give up?'),
                        content: const Text('This will discard progress and you will not gain points.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Give up')),
                        ],
                      ),
                    );
                    if (ok == true) await _giveUpAndExit();
                  },
                  child: const Text('Give up'),
                ),
              ),
            ] else ...[
              // Not resting (idle or working) -> no claim; still allow Give up
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (_) => AlertDialog(
                        title: const Text('Give up?'),
                        content: const Text('This will discard progress and you will not gain points.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Give up')),
                        ],
                      ),
                    );
                    if (ok == true) await _giveUpAndExit();
                  },
                  child: const Text('Give up'),
                ),
              ),
            ],
            if (kDebugMode) ...[
              const Divider(height: 32),
              Text('Debug Time', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Row(
                children: [
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton(onPressed: () => setState(() => _timeFactor = 1), child: const Text('1×')),
                      OutlinedButton(onPressed: () => setState(() => _timeFactor = 10), child: const Text('10×')),
                      OutlinedButton(onPressed: () => setState(() => _timeFactor = 60), child: const Text('60×')),
                      OutlinedButton(onPressed: () => setState(() => _timeFactor = 3600), child: const Text('3600×')),
                    ],
                  ),
                  const Spacer(),
                  Text('${_timeFactor.toStringAsFixed(0)}×'),
                ],
              ),
              Slider(
                value: _timeFactor.clamp(1.0, 3600.0),
                min: 1,
                max: 3600,
                divisions: 12,
                label: '${_timeFactor.toStringAsFixed(0)}×',
                onChanged: (v) => setState(() => _timeFactor = v),
              ),
            ],

          ],
        ),
      ),
    );
  }

  Widget _taskTile(int idx) {
    final t = widget.todoAdventure.todoList[idx];
    final worked = _taskWorkSeconds[idx] ?? 0;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: ListTile(
        title: Text(t.content),
        subtitle: Text(
          'Expected: ${t.expected} min • Uncertainty: ${t.uncertainty.toStringAsFixed(2)}'
              '${worked > 0 ? ' • Worked: ${worked ~/ 60}m' : ''}',
        ),
        trailing: ElevatedButton(
          onPressed: () {
            if (_mode == _Mode.resting) {
              _pickNextDuringRest(idx);
            } else {
              _startTask(idx);
            }
          },
          child: const Text('Select'),
        ),
      ),
    );
  }
}
