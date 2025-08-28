// lib/screens/timer_screen.dart
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_project/actors/adventure.dart';
import 'package:flutter_project/services/notification_service.dart';

import '../actors/focus_session_result.dart';

class TimerScreen extends StatefulWidget {
  const TimerScreen({Key? key, required this.adventure}) : super(key: key);
  final FocusAdventure adventure;

  @override
  State<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends State<TimerScreen> with WidgetsBindingObserver {
  // ---------- Phase state ----------
  bool _isFocusing = true;

  // Targets (seconds)
  late final int _focusTarget = widget.adventure.focusTime * 60;
  late final int _restTarget = widget.adventure.restTime * 60;

  // Elapsed in current phase (seconds) — driven by timestamps
  int _phaseElapsed = 0;

  // Totals (seconds)
  int _focusedSecs = 0;
  int _focusOvershootSecs = 0;
  int _restedSecs = 0;
  int _restOvershootSecs = 0;
  int _cyclesCompleted = 0;

  // Timestamps
  DateTime _startedAt = DateTime.now();
  DateTime _phaseStartedAt = DateTime.now();
  DateTime _lastSavedAt = DateTime.now();

  // Tickers
  Timer? _uiTicker;      // UI refresh (does not drive logic)
  Timer? _autosaveTick;  // periodic persist

  // Debug time multiplier (1x..3600x)
  double _timeFactor = 1.0;

  static const int _notifId = 9001; // one scheduled notification per screen

  String get _saveKey => 'focus_session:${widget.adventure.name}';
  String get _activeKey => 'active_session';

  // ---------- Lifecycle ----------
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadOrStartFresh().then((_) {
      _startUiTicker();
      _startAutosave();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _uiTicker?.cancel();
    _autosaveTick?.cancel();
    _persist();
    _cancelPhaseEndNotification();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _persist();
      _cancelPhaseEndNotification();
    } else if (state == AppLifecycleState.resumed) {
      _catchUpFromTimestamps();
      _schedulePhaseEndNotification();
    }
  }

  // ---------- Time helpers ----------
  int get _targetSecs => _isFocusing ? _focusTarget : _restTarget;

  int _elapsedSince(DateTime start) {
    final real = DateTime.now().difference(start).inSeconds;
    final scaled = (real * _timeFactor).floor();
    return scaled < 0 ? 0 : scaled;
  }

  // Bring the session current based on timestamps; DO NOT auto-switch phases.
  void _catchUpFromTimestamps() {
    final now = DateTime.now();
    _phaseElapsed = _elapsedSince(_phaseStartedAt);
    _lastSavedAt = now;
    if (mounted) setState(() {});
  }

  // ---------- Manual finishes ----------
  Future<void> _finishFocusPhaseManual() async {
    // Only valid if time is over; UI ensures that
    _catchUpFromTimestamps();
    final onTime = _phaseElapsed.clamp(0, _focusTarget);
    final over = (_phaseElapsed - _focusTarget).clamp(0, _phaseElapsed);

    _focusedSecs += onTime;
    _focusOvershootSecs += over;

    _isFocusing = false;
    _phaseStartedAt = DateTime.now();
    _phaseElapsed = 0;
    setState(() {});
    await _persist();
    await _cancelPhaseEndNotification();
    await _schedulePhaseEndNotification();
  }

  Future<void> _finishRestPhaseManual() async {
    _catchUpFromTimestamps();
    final onTime = _phaseElapsed.clamp(0, _restTarget);
    final over = (_phaseElapsed - _restTarget).clamp(0, _phaseElapsed);

    _restedSecs += onTime;
    _restOvershootSecs += over;

    _cyclesCompleted += 1;
    _isFocusing = true;
    _phaseStartedAt = DateTime.now();
    _phaseElapsed = 0;
    setState(() {});
    await _persist();
    await _cancelPhaseEndNotification();
    await _schedulePhaseEndNotification();
  }

  Future<void> _resetPhaseTimer() async {
    _phaseStartedAt = DateTime.now();
    _phaseElapsed = 0;
    setState(() {});
    await _persist();
    await _cancelPhaseEndNotification();
    await _schedulePhaseEndNotification();
  }

  // ---------- UI ticker & autosave ----------
  void _startUiTicker() {
    _uiTicker?.cancel();
    _uiTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        _phaseElapsed = _elapsedSince(_phaseStartedAt).clamp(0, 1 << 31);
      });
    });
  }

  void _startAutosave() {
    _autosaveTick?.cancel();
    _autosaveTick = Timer.periodic(const Duration(seconds: 5), (_) {
      _persist();
    });
  }

  // ---------- Persistence ----------
  Future<void> _loadOrStartFresh() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_saveKey);
    if (raw == null) {
      // Fresh
      _resetAllState();
      await _markActive();
      await _schedulePhaseEndNotification();
      return;
    }

    final map = jsonDecode(raw) as Map<String, dynamic>;
    _isFocusing = map['isFocusing'] as bool? ?? true;
    _focusedSecs = map['focusedSecs'] as int? ?? 0;
    _focusOvershootSecs = map['focusOvershootSecs'] as int? ?? 0;
    _restedSecs = map['restedSecs'] as int? ?? 0;
    _restOvershootSecs = map['restOvershootSecs'] as int? ?? 0;
    _cyclesCompleted = map['cyclesCompleted'] as int? ?? 0;
    _startedAt =
        DateTime.tryParse(map['startedAt'] as String? ?? '') ?? DateTime.now();
    _phaseStartedAt = DateTime.tryParse(map['phaseStartedAt'] as String? ?? '') ??
        DateTime.now();
    _lastSavedAt =
        DateTime.tryParse(map['lastSavedAt'] as String? ?? '') ?? DateTime.now();

    await _markActive();
    _catchUpFromTimestamps();
    await _cancelPhaseEndNotification();
    await _schedulePhaseEndNotification();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    // Keep elapsed up-to-date before saving
    _catchUpFromTimestamps();

    final now = DateTime.now();
    final data = <String, dynamic>{
      'isFocusing': _isFocusing,
      'focusedSecs': _focusedSecs,
      'focusOvershootSecs': _focusOvershootSecs,
      'restedSecs': _restedSecs,
      'restOvershootSecs': _restOvershootSecs,
      'cyclesCompleted': _cyclesCompleted,
      'startedAt': _startedAt.toIso8601String(),
      'phaseStartedAt': _phaseStartedAt.toIso8601String(),
      'lastSavedAt': now.toIso8601String(),
      // Static for reference
      'focusTarget': _focusTarget,
      'restTarget': _restTarget,
      'adventureName': widget.adventure.name,
    };

    await prefs.setString(_saveKey, jsonEncode(data));
    _lastSavedAt = now;
  }

  Future<void> _clearPersisted() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_saveKey);
  }

  // Active session marker (for auto-resume)
  Future<void> _markActive() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _activeKey,
      jsonEncode({
        'type': 'focus',
        'adventureName': widget.adventure.name,
        'focusTarget': _focusTarget,
        'restTarget': _restTarget,
      }),
    );
  }

  // ---------- Notifications (Android only via NotificationService) ----------
  Future<void> _schedulePhaseEndNotification() async {
    final remainingSecs = _targetSecs - _elapsedSince(_phaseStartedAt);
    final safe = remainingSecs <= 0 ? 1 : remainingSecs;
    final scheduleAfter = kDebugMode ? (safe / _timeFactor) : safe.toDouble();

    final title = _isFocusing ? 'Focus finished' : 'Rest finished';
    final body = _isFocusing
        ? 'Time to take a ${widget.adventure.restTime} min break.'
        : 'Break over. Focus ${widget.adventure.focusTime} min!';
    await NotificationService.I.scheduleAfter(
      after: Duration(seconds: scheduleAfter.ceil()),
      title: title,
      body: body,
      id: _notifId,
    );
  }

  Future<void> _cancelPhaseEndNotification() =>
      NotificationService.I.cancel(_notifId);

  // ---------- Claim / Give up ----------
  Future<void> _claimAndExit() async {
    _catchUpFromTimestamps();
    await _persist();
    await _cancelPhaseEndNotification();

    final result = FocusSessionResult(
      adventureName: widget.adventure.name,
      startedAt: _startedAt,
      endedAt: DateTime.now(),
      focusSeconds: _focusedSecs,
      restSeconds: _restedSecs,
      focusOvershootSeconds: _focusOvershootSecs,
      restOvershootSeconds: _restOvershootSecs,
      cyclesCompleted: _cyclesCompleted,
    );

    await _clearPersisted();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_activeKey);

    _resetAllState();

    if (mounted) {
      Navigator.pop(context, result);
    }
  }

  Future<void> _giveUpAndExit() async {
    await _clearPersisted();
    await _cancelPhaseEndNotification();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_activeKey);

    _resetAllState();

    if (mounted) Navigator.pop(context, null); // no reward
  }

  void _resetAllState() {
    _isFocusing = true;

    _phaseElapsed = 0;

    _focusedSecs = 0;
    _focusOvershootSecs = 0;
    _restedSecs = 0;
    _restOvershootSecs = 0;
    _cyclesCompleted = 0;

    final now = DateTime.now();
    _startedAt = now;
    _phaseStartedAt = now;
    _lastSavedAt = now;
  }

  // ---------- UI ----------
  String _fmt(int secs) {
    final m = secs ~/ 60, s = secs % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final phaseElapsedView = _elapsedSince(_phaseStartedAt).clamp(0, 1 << 31);
    final remaining = _targetSecs - phaseElapsedView;
    final isOver = remaining <= 0;

    return WillPopScope(
      onWillPop: () async => false, // block system back
      child: Scaffold(
        appBar: AppBar(
          title: Text("Passive: ${widget.adventure.name}"),
          automaticallyImplyLeading: false, // no back chevron
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              _isFocusing ? "You're focusing" : "You're resting",
              style: Theme.of(context).textTheme.titleLarge,
            ),

            const SizedBox(height: 12),
            Row(
              children: [
                const Text('Phase elapsed: '),
                Text(_fmt(phaseElapsedView)),
                const Spacer(),
                const Text('Target: '),
                Text(_fmt(_targetSecs)),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const Text('Remaining: '),
                Text(
                  _fmt(remaining.abs()),
                  style: TextStyle(
                    color: remaining < 0
                        ? Theme.of(context).colorScheme.error
                        : null,
                  ),
                ),
                if (remaining < 0) const SizedBox(width: 8),
                if (remaining < 0) const Icon(Icons.timer_off, size: 16),
              ],
            ),

            const Divider(height: 24),
            Text('Totals (this session)',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            Text('Focused: ${_focusedSecs ~/ 60} min (+${_focusedSecs % 60}s)'),
            Text('Focus overshoot: ${_focusOvershootSecs ~/ 60} min (+${_focusOvershootSecs % 60}s)'),
            Text('Rested: ${_restedSecs ~/ 60} min (+${_restedSecs % 60}s)'),
            Text('Rest overshoot: ${_restOvershootSecs ~/ 60} min (+${_restOvershootSecs % 60}s)'),
            Text('Cycles completed: $_cyclesCompleted'),
            Text('Last saved: ${_lastSavedAt.toLocal()}'),

            const SizedBox(height: 16),
            Row(
              children: [
                if (_isFocusing && isOver)
                  FilledButton(
                    onPressed: _finishFocusPhaseManual,
                    child: const Text("Focus Done"),
                  ),
                if (!_isFocusing && isOver)
                  FilledButton(
                    onPressed: _finishRestPhaseManual,
                    child: const Text("Rest Done"),
                  ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: _resetPhaseTimer,
                  child: const Text("Reset timer"),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (_) => AlertDialog(
                        title: const Text('Give up?'),
                        content: const Text(
                            'This will discard this session and you will not gain points.'),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('Cancel')),
                          FilledButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: const Text('Give up')),
                        ],
                      ),
                    );
                    if (ok == true) await _giveUpAndExit();
                  },
                  child: const Text('Give up'),
                ),
              ],
            ),

            const SizedBox(height: 24),
            if (!_isFocusing) ...[
              const Text("Claim points for focused minutes."),
              TextButton(
                onPressed: _claimAndExit,
                child: const Text("Claim and exit"),
              ),
            ] else ...[
              Text(
                "You can claim during your rest.",
                style: Theme.of(context).textTheme.bodySmall,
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
                      OutlinedButton(
                          onPressed: () => setState(() => _timeFactor = 1),
                          child: const Text('1×')),
                      OutlinedButton(
                          onPressed: () => setState(() => _timeFactor = 10),
                          child: const Text('10×')),
                      OutlinedButton(
                          onPressed: () => setState(() => _timeFactor = 60),
                          child: const Text('60×')),
                      OutlinedButton(
                          onPressed: () => setState(() => _timeFactor = 3600),
                          child: const Text('3600×')),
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
}
