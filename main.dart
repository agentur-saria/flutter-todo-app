import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const TodoApp());
}

class Todo {
  final String id;
  final String text;
  final bool done;
  final DateTime createdAt;

  Todo({
    required this.id,
    required this.text,
    required this.done,
    required this.createdAt,
  });

  Todo copyWith({String? id, String? text, bool? done, DateTime? createdAt}) {
    return Todo(
      id: id ?? this.id,
      text: text ?? this.text,
      done: done ?? this.done,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'text': text,
    'done': done,
    'createdAt': createdAt.toIso8601String(),
  };

  static Todo fromMap(Map<String, dynamic> map) => Todo(
    id: map['id'] as String,
    text: map['text'] as String,
    done: map['done'] as bool,
    createdAt: DateTime.parse(map['createdAt'] as String),
  );
}

class TodoApp extends StatelessWidget {
  const TodoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ToDo App',
      home: const TodoHome(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class TodoHome extends StatefulWidget {
  const TodoHome({super.key});

  @override
  State<TodoHome> createState() => _TodoHomeState();
}

class _TodoHomeState extends State<TodoHome> {
  static const _storageKey = 'todos_v1';
  final TextEditingController _controller = TextEditingController();
  final FocusNode _inputFocus = FocusNode();

  List<Todo> _todos = [];
  int _tabIndex = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadTodos();
  }

  Future<void> _loadTodos() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = prefs.getString(_storageKey);
    if (jsonString != null) {
      final List decoded = json.decode(jsonString) as List;
      _todos = decoded
          .map((e) => Todo.fromMap(Map<String, dynamic>.from(e)))
          .toList();
      // sort by createdAt asc
      _todos.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    }
    setState(() {
      _loading = false;
    });
  }

  Future<void> _saveTodos() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = json.encode(_todos.map((t) => t.toMap()).toList());
    await prefs.setString(_storageKey, jsonString);
  }

  void _addTodo() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    setState(() {
      final id = DateTime.now().millisecondsSinceEpoch.toString();
      _todos.add(
        Todo(id: id, text: text, done: false, createdAt: DateTime.now()),
      );
      _controller.clear();
    });
    _saveTodos();
    _inputFocus.requestFocus();
  }

  void _toggleDone(Todo t, bool? value) {
    setState(() {
      final idx = _todos.indexWhere((x) => x.id == t.id);
      if (idx != -1) {
        _todos[idx] = _todos[idx].copyWith(done: value ?? false);
      }
    });
    _saveTodos();
  }

  void _deleteTodo(String id) {
    setState(() {
      _todos.removeWhere((t) => t.id == id);
    });
    _saveTodos();
  }

  void _clearDone() {
    setState(() {
      _todos.removeWhere((t) => t.done);
    });
    _saveTodos();
  }

  @override
  Widget build(BuildContext context) {
    final open = _todos.where((t) => !t.done).toList();
    final done = _todos.where((t) => t.done).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(_tabIndex == 0 ? 'Aufgabenliste' : 'Erledigt'),
        backgroundColor: Colors.lightGreen,
        actions: _tabIndex == 1 && done.isNotEmpty
            ? [
                IconButton(
                  tooltip: 'Leeren',
                  onPressed: _clearDone,
                  icon: const Icon(Icons.delete_sweep_outlined),
                ),
              ]
            : null,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : IndexedStack(
              index: _tabIndex,
              children: [
                // HOME TAB: input field under AppBar + open todos
                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _controller,
                              focusNode: _inputFocus,
                              decoration: const InputDecoration(
                                hintText: 'Neue Aufgabe...',
                                border: OutlineInputBorder(),
                              ),
                              onSubmitted: (_) => _addTodo(),
                              textInputAction: TextInputAction.done,
                            ),
                          ),
                          const SizedBox(width: 12),
                          FilledButton.icon(
                            onPressed: _addTodo,
                            icon: const Icon(Icons.add),
                            label: const Text('Hinzufügen'),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 0),
                    Expanded(
                      child: open.isEmpty
                          ? const _EmptyState(
                              icon: Icons.inbox_outlined,
                              title: 'Nichts zu tun',
                              subtitle: 'Füge eine Aufgabe hinzu.',
                            )
                          : ListView.separated(
                              itemCount: open.length,
                              separatorBuilder: (_, __) =>
                                  const Divider(height: 0),
                              itemBuilder: (context, index) {
                                final t = open[index];
                                return Dismissible(
                                  key: ValueKey(t.id),
                                  background: _swipeBg(context, true),
                                  secondaryBackground: _swipeBg(context, false),
                                  onDismissed: (_) => _deleteTodo(t.id),
                                  child: CheckboxListTile(
                                    value: t.done,
                                    onChanged: (v) => _toggleDone(t, v),
                                    title: Text(t.text),
                                    subtitle: Text(
                                      'Erstellt ${_friendlyDate(t.createdAt)}',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall,
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),

                // DONE TAB
                done.isEmpty
                    ? const _EmptyState(
                        icon: Icons.check_circle_outline,
                        title: 'Keine erledigten Aufgaben',
                        subtitle: 'Schließe deine erste Aufgabe ab!',
                      )
                    : ListView.separated(
                        itemCount: done.length,
                        separatorBuilder: (_, __) => const Divider(height: 0),
                        itemBuilder: (context, index) {
                          final t = done[index];
                          return Dismissible(
                            key: ValueKey(t.id),
                            background: _swipeBg(context, true),
                            secondaryBackground: _swipeBg(context, false),
                            onDismissed: (_) => _deleteTodo(t.id),
                            child: CheckboxListTile(
                              value: t.done,
                              onChanged: (v) => _toggleDone(t, v),
                              title: Text(
                                t.text,
                                style: const TextStyle(
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                              subtitle: Text(
                                'Erledigt • ${_friendlyDate(t.createdAt)}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                          );
                        },
                      ),
              ],
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.list_alt_outlined),
            label: 'Aufgaben',
          ),
          NavigationDestination(
            icon: Icon(Icons.done_all_outlined),
            label: 'Erledigt',
          ),
        ],
      ),
    );
  }

  static Widget _swipeBg(BuildContext context, bool left) {
    final icon = Icons.delete_outline;
    return Container(
      alignment: left ? Alignment.centerLeft : Alignment.centerRight,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      color: Theme.of(context).colorScheme.errorContainer,
      child: Icon(icon, color: Theme.of(context).colorScheme.onErrorContainer),
    );
  }

  String _friendlyDate(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final d = DateTime(dt.year, dt.month, dt.day);
    if (d == today) return 'today';
    if (d == today.subtract(const Duration(days: 1))) return 'yesterday';
    return '${dt.year}-${_two(dt.month)}-${_two(dt.day)}';
    // You could expand this with time-of-day if you like.
  }

  String _two(int n) => n.toString().padLeft(2, '0');
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 12),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.outline,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
