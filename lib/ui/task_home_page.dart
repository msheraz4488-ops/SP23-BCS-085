import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:quiz2_crud_app/models/task.dart';
import 'package:quiz2_crud_app/models/task_bundle.dart';
import 'package:quiz2_crud_app/state/task_controller.dart';

class TaskHomePage extends StatefulWidget {
  const TaskHomePage({super.key, required this.controller});

  final TaskController controller;

  @override
  State<TaskHomePage> createState() => _TaskHomePageState();
}

class _TaskHomePageState extends State<TaskHomePage> {
  File? _lastExport;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.controller.initialize();
    });
    widget.controller.addListener(_handleMessage);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleMessage);
    super.dispose();
  }

  void _handleMessage() {
    final message = widget.controller.lastMessage;
    if (message == null || !mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
    widget.controller.clearMessage();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        return DefaultTabController(
          length: 3,
          child: Scaffold(
            appBar: AppBar(
              title: const Text('Task Manager Pro'),
              actions: [
                PopupMenuButton<String>(
                  tooltip: 'Export options',
                  onSelected: _handleExportSelection,
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'csv', child: Text('Export CSV')),
                    PopupMenuItem(value: 'pdf', child: Text('Export PDF')),
                    PopupMenuItem(
                      value: 'email',
                      child: Text('Share as Email Attachment'),
                    ),
                  ],
                ),
                IconButton(
                  onPressed: _openSettings,
                  icon: const Icon(Icons.tune),
                  tooltip: 'Customization',
                ),
              ],
              bottom: const TabBar(
                tabs: [
                  Tab(text: 'Today Task'),
                  Tab(text: 'Completed Task'),
                  Tab(text: 'Repeated Task'),
                ],
              ),
            ),
            floatingActionButton: FloatingActionButton.extended(
              onPressed: () => _openTaskForm(),
              icon: const Icon(Icons.add_task),
              label: const Text('Add Task'),
            ),
            body: widget.controller.isLoading
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(
                    children: [
                      _TaskSectionList(
                        title: 'Today',
                        items: widget.controller.todayTasks,
                        onEdit: _openTaskForm,
                        onDelete: _deleteTask,
                        onComplete: _toggleTask,
                        onToggleSubtask: _toggleSubtask,
                      ),
                      _TaskSectionList(
                        title: 'Completed',
                        items: widget.controller.completedTasks,
                        onEdit: _openTaskForm,
                        onDelete: _deleteTask,
                        onComplete: _toggleTask,
                        onToggleSubtask: _toggleSubtask,
                      ),
                      _TaskSectionList(
                        title: 'Repeated',
                        items: widget.controller.repeatedTasks,
                        onEdit: _openTaskForm,
                        onDelete: _deleteTask,
                        onComplete: _toggleTask,
                        onToggleSubtask: _toggleSubtask,
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }

  Future<void> _handleExportSelection(String value) async {
    switch (value) {
      case 'csv':
        _lastExport = await widget.controller.exportCsv();
        break;
      case 'pdf':
        _lastExport = await widget.controller.exportPdf();
        break;
      case 'email':
        _lastExport ??= await widget.controller.exportCsv();
        await widget.controller.emailLastExport(_lastExport!);
        break;
    }
  }

  Future<void> _openTaskForm([TaskBundle? existing]) async {
    await showDialog<void>(
      context: context,
      builder: (context) => _TaskFormDialog(
        existing: existing,
        defaultSound: widget.controller.defaultSound,
        onSave:
            ({
              required title,
              required description,
              required category,
              required dueAt,
              required repeatType,
              required repeatDays,
              required notificationsEnabled,
              required subtasks,
            }) async {
              if (existing == null) {
                await widget.controller.addTask(
                  title: title,
                  description: description,
                  category: category,
                  dueAt: dueAt,
                  repeatType: repeatType,
                  repeatDays: repeatDays,
                  notificationsEnabled: notificationsEnabled,
                  subtasks: subtasks,
                );
              } else {
                await widget.controller.updateTask(
                  existing: existing.task,
                  title: title,
                  description: description,
                  category: category,
                  dueAt: dueAt,
                  repeatType: repeatType,
                  repeatDays: repeatDays,
                  notificationsEnabled: notificationsEnabled,
                  subtasks: subtasks,
                );
              }
            },
      ),
    );
  }

  Future<void> _deleteTask(TaskBundle bundle) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete task?'),
        content: Text('Delete "${bundle.task.title}" permanently?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (shouldDelete == true) {
      await widget.controller.deleteTask(bundle.task.id!);
    }
  }

  Future<void> _toggleTask(TaskBundle bundle, bool value) async {
    await widget.controller.setTaskCompleted(bundle.task, value);
  }

  Future<void> _toggleSubtask(
    TaskBundle bundle,
    int subtaskId,
    bool value,
  ) async {
    await widget.controller.setSubTaskCompleted(
      bundle: bundle,
      subTaskId: subtaskId,
      value: value,
    );
  }

  Future<void> _openSettings() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        bool darkMode = widget.controller.isDarkMode;
        String selectedSound = widget.controller.defaultSound;

        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Customization Options',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    title: const Text('Dark mode'),
                    value: darkMode,
                    onChanged: (value) async {
                      setSheetState(() => darkMode = value);
                      await widget.controller.setDarkMode(value);
                    },
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: selectedSound,
                    decoration: const InputDecoration(
                      labelText: 'Notification sound profile',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'Default',
                        child: Text('Default'),
                      ),
                      DropdownMenuItem(value: 'Chime', child: Text('Chime')),
                      DropdownMenuItem(value: 'Silent', child: Text('Silent')),
                    ],
                    onChanged: (value) async {
                      if (value == null) {
                        return;
                      }
                      setSheetState(() => selectedSound = value);
                      await widget.controller.setDefaultSound(value);
                    },
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Exports are saved in app documents under /exports.',
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _TaskSectionList extends StatelessWidget {
  const _TaskSectionList({
    required this.title,
    required this.items,
    required this.onEdit,
    required this.onDelete,
    required this.onComplete,
    required this.onToggleSubtask,
  });

  final String title;
  final List<TaskBundle> items;
  final Future<void> Function(TaskBundle bundle) onEdit;
  final Future<void> Function(TaskBundle bundle) onDelete;
  final Future<void> Function(TaskBundle bundle, bool value) onComplete;
  final Future<void> Function(TaskBundle bundle, int subtaskId, bool value)
  onToggleSubtask;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Center(child: Text('No tasks in $title view.'));
    }

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final bundle = items[index];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        bundle.task.title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    Checkbox(
                      value: bundle.task.isCompleted,
                      onChanged: (value) {
                        if (value != null) {
                          onComplete(bundle, value);
                        }
                      },
                    ),
                  ],
                ),
                Text(bundle.task.description),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Chip(
                      label: Text('Category: ${bundle.task.category}'),
                      avatar: const Icon(Icons.category, size: 18),
                    ),
                    Chip(
                      label: Text(
                        'Due: ${DateFormat('MMM d, y HH:mm').format(bundle.task.dueAt)}',
                      ),
                      avatar: const Icon(Icons.schedule, size: 18),
                    ),
                    Chip(
                      label: Text('Repeat: ${bundle.task.repeatType.name}'),
                      avatar: const Icon(Icons.repeat, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: bundle.progress,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(999),
                ),
                const SizedBox(height: 4),
                Text(
                  'Progress: ${(bundle.progress * 100).toStringAsFixed(0)}%',
                ),
                if (bundle.subtasks.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  const Text('Subtasks'),
                  const SizedBox(height: 2),
                  ...bundle.subtasks.map(
                    (subtask) => CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(subtask.title),
                      value: subtask.isCompleted,
                      onChanged: (value) {
                        if (value != null) {
                          onToggleSubtask(bundle, subtask.id!, value);
                        }
                      },
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: () => onEdit(bundle),
                      icon: const Icon(Icons.edit),
                      label: const Text('Edit'),
                    ),
                    TextButton.icon(
                      onPressed: () => onDelete(bundle),
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Delete'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TaskFormDialog extends StatefulWidget {
  const _TaskFormDialog({
    required this.defaultSound,
    required this.onSave,
    this.existing,
  });

  final TaskBundle? existing;
  final String defaultSound;
  final Future<void> Function({
    required String title,
    required String description,
    required String category,
    required DateTime dueAt,
    required TaskRepeatType repeatType,
    required List<int> repeatDays,
    required bool notificationsEnabled,
    required List<String> subtasks,
  })
  onSave;

  @override
  State<_TaskFormDialog> createState() => _TaskFormDialogState();
}

class _TaskFormDialogState extends State<_TaskFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _categoryController;
  late final TextEditingController _subtaskController;

  late DateTime _dueAt;
  late TaskRepeatType _repeatType;
  late bool _notificationsEnabled;
  late List<int> _repeatDays;
  late List<String> _subtasks;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _titleController = TextEditingController(text: existing?.task.title ?? '');
    _descriptionController = TextEditingController(
      text: existing?.task.description ?? '',
    );
    _categoryController = TextEditingController(
      text: existing?.task.category ?? 'General',
    );
    _subtaskController = TextEditingController();

    _dueAt =
        existing?.task.dueAt ?? DateTime.now().add(const Duration(hours: 2));
    _repeatType = existing?.task.repeatType ?? TaskRepeatType.none;
    _notificationsEnabled = existing?.task.notificationsEnabled ?? true;
    _repeatDays = List<int>.from(existing?.task.repeatDays ?? <int>[]);
    _subtasks =
        existing?.subtasks.map((item) => item.title).toList() ?? <String>[];
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _categoryController.dispose();
    _subtaskController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existing != null;

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isEditing ? 'Edit Task' : 'Add Task',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _titleController,
                  decoration: const InputDecoration(labelText: 'Task title'),
                  validator: (value) => (value == null || value.trim().isEmpty)
                      ? 'Required'
                      : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Description'),
                  validator: (value) => (value == null || value.trim().isEmpty)
                      ? 'Required'
                      : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _categoryController,
                  decoration: const InputDecoration(labelText: 'Category'),
                  validator: (value) => (value == null || value.trim().isEmpty)
                      ? 'Required'
                      : null,
                ),
                const SizedBox(height: 10),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Due date & time'),
                  subtitle: Text(
                    DateFormat('EEE, MMM d y - HH:mm').format(_dueAt),
                  ),
                  trailing: OutlinedButton(
                    onPressed: _pickDueDateTime,
                    child: const Text('Pick'),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<TaskRepeatType>(
                  initialValue: _repeatType,
                  decoration: const InputDecoration(labelText: 'Repeat mode'),
                  items: TaskRepeatType.values
                      .map(
                        (value) => DropdownMenuItem(
                          value: value,
                          child: Text(value.name),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value == null) {
                      return;
                    }
                    setState(() => _repeatType = value);
                  },
                ),
                if (_repeatType == TaskRepeatType.weekly) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    children: [
                      _weekdayChip(1, 'Mon'),
                      _weekdayChip(2, 'Tue'),
                      _weekdayChip(3, 'Wed'),
                      _weekdayChip(4, 'Thu'),
                      _weekdayChip(5, 'Fri'),
                      _weekdayChip(6, 'Sat'),
                      _weekdayChip(7, 'Sun'),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Enable local notification'),
                  subtitle: Text('Sound profile: ${widget.defaultSound}'),
                  value: _notificationsEnabled,
                  onChanged: (value) =>
                      setState(() => _notificationsEnabled = value),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _subtaskController,
                  decoration: InputDecoration(
                    labelText: 'Add subtask',
                    suffixIcon: IconButton(
                      onPressed: _addSubtask,
                      icon: const Icon(Icons.add),
                    ),
                  ),
                  onFieldSubmitted: (_) => _addSubtask(),
                ),
                const SizedBox(height: 6),
                if (_subtasks.isNotEmpty)
                  ..._subtasks.asMap().entries.map(
                    (entry) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.subdirectory_arrow_right),
                      title: Text(entry.value),
                      trailing: IconButton(
                        onPressed: () {
                          setState(() => _subtasks.removeAt(entry.key));
                        },
                        icon: const Icon(Icons.close),
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: _submit,
                        child: Text(isEditing ? 'Update' : 'Create'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _weekdayChip(int day, String label) {
    final selected = _repeatDays.contains(day);
    return FilterChip(
      selected: selected,
      label: Text(label),
      onSelected: (value) {
        setState(() {
          if (value) {
            _repeatDays.add(day);
          } else {
            _repeatDays.remove(day);
          }
        });
      },
    );
  }

  Future<void> _pickDueDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _dueAt,
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );
    if (date == null || !mounted) {
      return;
    }

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_dueAt),
    );
    if (time == null) {
      return;
    }

    setState(() {
      _dueAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  void _addSubtask() {
    final text = _subtaskController.text.trim();
    if (text.isEmpty) {
      return;
    }

    setState(() {
      _subtasks.add(text);
      _subtaskController.clear();
    });
  }

  Future<void> _submit() async {
    final valid = _formKey.currentState?.validate() ?? false;
    if (!valid) {
      return;
    }

    if (_repeatType == TaskRepeatType.weekly && _repeatDays.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select at least one weekday for weekly repeat.'),
        ),
      );
      return;
    }

    await widget.onSave(
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim(),
      category: _categoryController.text.trim(),
      dueAt: _dueAt,
      repeatType: _repeatType,
      repeatDays: _repeatDays,
      notificationsEnabled: _notificationsEnabled,
      subtasks: _subtasks,
    );

    if (mounted) {
      Navigator.pop(context);
    }
  }
}
