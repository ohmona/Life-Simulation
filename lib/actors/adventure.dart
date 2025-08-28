import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// --- Your models (or import them) ---
class Adventure {
  const Adventure({required this.name, required this.bPassive});
  final String name;
  final bool bPassive;
}

class FocusAdventure extends Adventure {
  FocusAdventure({
    required super.name,
    super.bPassive = true,
    required this.focusTime,
    required this.restTime,
  });

  final int focusTime;
  final int restTime;

  @override
  String toString() => 'FocusAdventure(name: $name, focus:$focusTime, rest:$restTime)';
}

class TodoAdventure extends Adventure {
  TodoAdventure({
    required super.name,
    super.bPassive = false,
    required this.todoList,
    required this.maxRestLimit,
  });

  final List<Todo> todoList;
  int get expectedTime => todoList.fold(0, (s, t) => s + t.expected);
  double get uncertainty => todoList.fold(0.0, (s, t) => s + t.uncertainty);
  final int maxRestLimit;

  @override
  String toString() =>
      'TodoAdventure(name: $name, todos:${todoList.length}, expected:$expectedTime, uncertainty:$uncertainty, maxRest:$maxRestLimit)';
}

class Todo {
  Todo({
    required this.content,
    required this.expected,
    required this.uncertainty,
  });

  final String content;
  final int expected;
  final double uncertainty;
}

// --- Dialog API ---
/// Shows a modal dialog to create either a FocusAdventure or a TodoAdventure.
/// Returns the created Adventure, or null if cancelled.
Future<Adventure?> showAdventureCreatorDialog(BuildContext context) {
  return showDialog<Adventure?>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _AdventureCreatorDialog(),
  );
}

// --- Internal UI ---
enum _AdventureType { focus, todo }

class _AdventureCreatorDialog extends StatefulWidget {
  const _AdventureCreatorDialog();

  @override
  State<_AdventureCreatorDialog> createState() => _AdventureCreatorDialogState();
}

class _AdventureCreatorDialogState extends State<_AdventureCreatorDialog> {
  final _formKey = GlobalKey<FormState>();

  // Common
  final _nameCtrl = TextEditingController();
  _AdventureType _type = _AdventureType.focus;

  // FocusAdventure fields
  final _focusTimeCtrl = TextEditingController(text: '25'); // minutes
  final _restTimeCtrl = TextEditingController(text: '5'); // minutes

  // TodoAdventure fields
  final _maxRestLimitCtrl = TextEditingController(text: '10');
  final List<_TodoRow> _todos = [ _TodoRow()];

  final _scrollCtrl = ScrollController();

  // Helpers
  static final _intFormatter = [FilteringTextInputFormatter.digitsOnly];
  static final _doubleFormatter = [
    FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,4}'))
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _focusTimeCtrl.dispose();
    _restTimeCtrl.dispose();
    _maxRestLimitCtrl.dispose();
    for (final t in _todos) {
      t.dispose();
    }
    _scrollCtrl.dispose();
    super.dispose();
  }

  int get _totalExpected =>
      _todos.fold(
          0, (s, row) => s + (int.tryParse(row.expectedCtrl.text) ?? 0));

  double get _totalUncertainty =>
      _todos.fold(
          0.0, (s, row) =>
      s + (double.tryParse(row.uncertaintyCtrl.text) ?? 0.0));

  void _addTodo() => setState(() => _todos.add(_TodoRow()));

  void _removeTodo(int index) {
    if (_todos.length == 1) return;
    setState(() {
      _todos.removeAt(index).dispose();
    });
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    if (_type == _AdventureType.focus) {
      final focus = int.parse(_focusTimeCtrl.text);
      final rest = int.parse(_restTimeCtrl.text);
      final adv = FocusAdventure(
        name: _nameCtrl.text.trim(),
        focusTime: focus,
        restTime: rest,
      );
      Navigator.of(context).pop(adv);
      return;
    }

    // _AdventureType.todo
    if (_todos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add at least one todo.')),
      );
      return;
    }

    final items = _todos.map((row) {
      return Todo(
        content: row.contentCtrl.text.trim(),
        expected: int.parse(row.expectedCtrl.text),
        uncertainty: double.parse(row.uncertaintyCtrl.text),
      );
    }).toList();

    final adv = TodoAdventure(
      name: _nameCtrl.text.trim(),
      todoList: items,
      maxRestLimit: int.parse(_maxRestLimitCtrl.text),
    );
    Navigator.of(context).pop(adv);
  }

  @override
  Widget build(BuildContext context) {
    final isTodo = _type == _AdventureType.todo;

    return AlertDialog(
      title: const Text('Create Adventure'),
      content: SizedBox(
        width: 520,
        height: 560, // give the viewport firm bounds
        child: Form(
          key: _formKey,
          child: Scrollbar(
            controller: _scrollCtrl,
            thumbVisibility: true,
            child: CustomScrollView(
              controller: _scrollCtrl,
              slivers: [
                // Header: type selector + name + (focus fields OR todo header)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text('Type:'),
                            const SizedBox(width: 12),
                            SegmentedButton<_AdventureType>(
                              segments: const [
                                ButtonSegment(
                                  value: _AdventureType.focus,
                                  label: Text('Focus'),
                                  icon: Icon(Icons.timer),
                                ),
                                ButtonSegment(
                                  value: _AdventureType.todo,
                                  label: Text('Todo'),
                                  icon: Icon(Icons.checklist),
                                ),
                              ],
                              selected: {_type},
                              onSelectionChanged: (s) =>
                                  setState(() => _type = s.first),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        TextFormField(
                          controller: _nameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Name',
                            hintText: 'e.g., Deep Work Session / Saturday Chores',
                            border: OutlineInputBorder(),
                          ),
                          textInputAction: TextInputAction.next,
                          validator: (v) =>
                          (v == null || v
                              .trim()
                              .isEmpty) ? 'Name is required' : null,
                        ),
                        const SizedBox(height: 12),

                        if (!isTodo)
                          _FocusFields(
                            focusCtrl: _focusTimeCtrl,
                            restCtrl: _restTimeCtrl,
                            intFormatter: _intFormatter,
                          ),

                        if (isTodo) ...[
                          _TodoFieldsHeader(
                            maxRestLimitCtrl: _maxRestLimitCtrl,
                            intFormatter: _intFormatter,
                          ),
                          const SizedBox(height: 8),
                        ],
                      ],
                    ),
                  ),
                ),

                // TODO list (sliver) — only when in TODO mode
                if (isTodo)
                  SliverReorderableList(
                    itemCount: _todos.length,
                    onReorder: (oldIndex, newIndex) {
                      setState(() {
                        if (newIndex > oldIndex) newIndex -= 1;
                        final item = _todos.removeAt(oldIndex);
                        _todos.insert(newIndex, item);
                      });
                    },
                    itemBuilder: (context, index) {
                      final row = _todos[index];
                      return ReorderableDelayedDragStartListener(
                        key: ValueKey(row),
                        index: index,
                        child: Card(
                          margin: const EdgeInsets.symmetric(
                              horizontal: 0, vertical: 6),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextFormField(
                                        controller: row.contentCtrl,
                                        decoration: const InputDecoration(
                                          labelText: 'Todo content',
                                          hintText: 'e.g., Write introduction',
                                          border: OutlineInputBorder(),
                                        ),
                                        validator: (v) =>
                                        (v == null || v
                                            .trim()
                                            .isEmpty) ? 'Required' : null,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    IconButton(
                                      tooltip: 'Remove',
                                      onPressed: () => _removeTodo(index),
                                      icon: const Icon(Icons.delete_outline),
                                    ),
                                    // drag handle is provided by ReorderableDelayedDragStartListener
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextFormField(
                                        controller: row.expectedCtrl,
                                        decoration: const InputDecoration(
                                          labelText: 'Expected (min)',
                                          border: OutlineInputBorder(),
                                        ),
                                        keyboardType: TextInputType.number,
                                        inputFormatters: _intFormatter,
                                        validator: (v) {
                                          final n = int.tryParse(v ?? '');
                                          if (n == null)
                                            return 'Enter a whole number';
                                          if (n <= 0) return 'Must be > 0';
                                          return null;
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: TextFormField(
                                        controller: row.uncertaintyCtrl,
                                        decoration: const InputDecoration(
                                          labelText: 'Uncertainty (min)',
                                          border: OutlineInputBorder(),
                                        ),
                                        keyboardType: const TextInputType
                                            .numberWithOptions(
                                          decimal: true,
                                        ),
                                        inputFormatters: _doubleFormatter,
                                        validator: (v) {
                                          final d = double.tryParse(v ?? '');
                                          if (d == null)
                                            return 'Enter a number';
                                          if (d < 0) return 'Must be ≥ 0';
                                          return null;
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),

                // Footer (Add button + live totals) — only when in TODO mode
                if (isTodo)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8, right: 6),
                      child: Row(
                        children: [
                          ElevatedButton.icon(
                            onPressed: _addTodo,
                            icon: const Icon(Icons.add),
                            label: const Text('Add todo'),
                          ),
                          const Spacer(),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text('Total expected: $_totalExpected min'),
                              Text(
                                'Total uncertainty: ${_totalUncertainty
                                    .toStringAsFixed(2)} min',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _submit,
          icon: const Icon(Icons.save),
          label: const Text('Create'),
        ),
      ],
    );
  }
}

// --- Sub-widgets ---
class _FocusFields extends StatelessWidget {
  const _FocusFields({
    required this.focusCtrl,
    required this.restCtrl,
    required this.intFormatter,
  });

  final TextEditingController focusCtrl;
  final TextEditingController restCtrl;
  final List<TextInputFormatter> intFormatter;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextFormField(
            controller: focusCtrl,
            decoration: const InputDecoration(
              labelText: 'Focus time (min)',
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.number,
            inputFormatters: intFormatter,
            validator: (v) {
              final n = int.tryParse(v ?? '');
              if (n == null) return 'Enter a whole number';
              if (n <= 0) return 'Must be > 0';
              return null;
            },
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: TextFormField(
            controller: restCtrl,
            decoration: const InputDecoration(
              labelText: 'Rest time (min)',
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.number,
            inputFormatters: intFormatter,
            validator: (v) {
              final n = int.tryParse(v ?? '');
              if (n == null) return 'Enter a whole number';
              if (n < 0) return 'Must be ≥ 0';
              return null;
            },
          ),
        ),
      ],
    );
  }
}

class _TodoFieldsHeader extends StatelessWidget {
  const _TodoFieldsHeader({
    required this.maxRestLimitCtrl,
    required this.intFormatter,
  });

  final TextEditingController maxRestLimitCtrl;
  final List<TextInputFormatter> intFormatter;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: maxRestLimitCtrl,
      decoration: const InputDecoration(
        labelText: 'Max rest limit (min)',
        helperText: 'Maximum cumulative rest time allowed during this adventure.',
        border: OutlineInputBorder(),
      ),
      keyboardType: TextInputType.number,
      inputFormatters: intFormatter,
      validator: (v) {
        final n = int.tryParse(v ?? '');
        if (n == null) return 'Enter a whole number';
        if (n < 0) return 'Must be ≥ 0';
        return null;
      },
    );
  }
}

class _TodoRow {
  final contentCtrl = TextEditingController();
  final expectedCtrl = TextEditingController(text: '30');
  final uncertaintyCtrl = TextEditingController(text: '5');
  void dispose() {
    contentCtrl.dispose();
    expectedCtrl.dispose();
    uncertaintyCtrl.dispose();
  }
}
