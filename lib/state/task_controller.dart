import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quiz2_crud_app/data/task_database.dart';
import 'package:quiz2_crud_app/models/task.dart';
import 'package:quiz2_crud_app/models/task_bundle.dart';
import 'package:quiz2_crud_app/services/export_service.dart';
import 'package:quiz2_crud_app/services/notification_service.dart';

class TaskController extends ChangeNotifier {
  TaskController({
    TaskDatabase? database,
    NotificationService? notifications,
    ExportService? exportService,
  }) : _database = database ?? TaskDatabase.instance,
       _notifications = notifications ?? NotificationService.instance,
       _exportService = exportService ?? ExportService();

  final TaskDatabase _database;
  final NotificationService _notifications;
  final ExportService _exportService;

  List<TaskBundle> _allTasks = [];
  bool _isLoading = true;
  bool _isDarkMode = false;
  String _defaultSound = 'Default';
  String? _lastMessage;

  bool get isLoading => _isLoading;
  bool get isDarkMode => _isDarkMode;
  String get defaultSound => _defaultSound;
  String? get lastMessage => _lastMessage;

  List<TaskBundle> get allTasks => List.unmodifiable(_allTasks);

  List<TaskBundle> get todayTasks {
    final now = DateTime.now();
    return _allTasks.where((bundle) {
      final due = bundle.task.dueAt;
      return !bundle.task.isCompleted &&
          due.year == now.year &&
          due.month == now.month &&
          due.day == now.day;
    }).toList();
  }

  List<TaskBundle> get completedTasks {
    return _allTasks.where((bundle) => bundle.task.isCompleted).toList();
  }

  List<TaskBundle> get repeatedTasks {
    return _allTasks
        .where((bundle) => bundle.task.repeatType != TaskRepeatType.none)
        .toList();
  }

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    await _notifications.initialize();
    await _loadSettings();
    await refresh();
  }

  Future<void> refresh() async {
    await _applyRepeatingTaskReset();
    _allTasks = await _database.fetchTaskBundles();
    _isLoading = false;
    notifyListeners();
  }

  Future<void> addTask({
    required String title,
    required String description,
    required String category,
    required DateTime dueAt,
    required TaskRepeatType repeatType,
    required List<int> repeatDays,
    required bool notificationsEnabled,
    required List<String> subtasks,
  }) async {
    final now = DateTime.now();
    final task = Task(
      title: title,
      description: description,
      category: category,
      dueAt: dueAt,
      repeatType: repeatType,
      repeatDays: repeatDays,
      isCompleted: false,
      notificationsEnabled: notificationsEnabled,
      notificationSound: _defaultSound,
      createdAt: now,
      updatedAt: now,
    );

    final taskId = await _database.insertTask(task, subtasks);
    await _notifications.scheduleForTask(task.copyWith(id: taskId));
    _lastMessage = 'Task created.';
    await refresh();
  }

  Future<void> updateTask({
    required Task existing,
    required String title,
    required String description,
    required String category,
    required DateTime dueAt,
    required TaskRepeatType repeatType,
    required List<int> repeatDays,
    required bool notificationsEnabled,
    required List<String> subtasks,
  }) async {
    final updated = existing.copyWith(
      title: title,
      description: description,
      category: category,
      dueAt: dueAt,
      repeatType: repeatType,
      repeatDays: repeatDays,
      notificationsEnabled: notificationsEnabled,
      updatedAt: DateTime.now(),
    );

    await _database.updateTask(updated, subtasks);
    await _notifications.cancelForTask(existing.id!);
    await _notifications.scheduleForTask(updated);
    _lastMessage = 'Task updated.';
    await refresh();
  }

  Future<void> deleteTask(int taskId) async {
    await _database.deleteTask(taskId);
    await _notifications.cancelForTask(taskId);
    _lastMessage = 'Task deleted.';
    await refresh();
  }

  Future<void> setTaskCompleted(Task task, bool value) async {
    await _database.setTaskCompleted(task.id!, value);
    if (value) {
      await _notifications.cancelForTask(task.id!);
    } else {
      await _notifications.scheduleForTask(task.copyWith(isCompleted: false));
    }
    _lastMessage = value
        ? 'Task marked complete.'
        : 'Task moved back to active.';
    await refresh();
  }

  Future<void> setSubTaskCompleted({
    required TaskBundle bundle,
    required int subTaskId,
    required bool value,
  }) async {
    await _database.setSubTaskCompleted(subTaskId, value);

    final refreshed = await _database.fetchTaskBundles();
    final sameTask = refreshed.firstWhere(
      (item) => item.task.id == bundle.task.id,
    );
    if (sameTask.subtasks.isNotEmpty) {
      final allDone = sameTask.subtasks.every((item) => item.isCompleted);
      if (allDone != sameTask.task.isCompleted) {
        await _database.setTaskCompleted(sameTask.task.id!, allDone);
      }
    }

    _lastMessage = 'Subtask updated.';
    await refresh();
  }

  Future<void> setDarkMode(bool value) async {
    _isDarkMode = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_dark_mode', value);
    notifyListeners();
  }

  Future<void> setDefaultSound(String value) async {
    _defaultSound = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('default_notification_sound', value);
    notifyListeners();
  }

  Future<File> exportCsv() async {
    final file = await _exportService.exportCsv(_allTasks);
    _lastMessage = 'CSV exported: ${file.path}';
    notifyListeners();
    return file;
  }

  Future<File> exportPdf() async {
    final file = await _exportService.exportPdf(_allTasks);
    _lastMessage = 'PDF exported: ${file.path}';
    notifyListeners();
    return file;
  }

  Future<void> emailLastExport(File file) async {
    await _exportService.shareViaEmail(file);
    _lastMessage = 'Opened share sheet for email export.';
    notifyListeners();
  }

  void clearMessage() {
    _lastMessage = null;
    notifyListeners();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _isDarkMode = prefs.getBool('is_dark_mode') ?? false;
    _defaultSound = prefs.getString('default_notification_sound') ?? 'Default';
  }

  Future<void> _applyRepeatingTaskReset() async {
    final current = await _database.fetchTaskBundles();
    final now = DateTime.now();

    for (final bundle in current) {
      final task = bundle.task;
      if (!task.isCompleted || task.repeatType == TaskRepeatType.none) {
        continue;
      }

      if (!now.isAfter(task.dueAt)) {
        continue;
      }

      final nextDue = _nextDueAfter(task, now);
      await _database.setTaskDueDate(task.id!, nextDue);
      await _notifications.scheduleForTask(
        task.copyWith(isCompleted: false, dueAt: nextDue),
      );
    }
  }

  DateTime _nextDueAfter(Task task, DateTime now) {
    final dueHour = task.dueAt.hour;
    final dueMinute = task.dueAt.minute;

    if (task.repeatType == TaskRepeatType.daily) {
      var candidate = DateTime(
        now.year,
        now.month,
        now.day,
        dueHour,
        dueMinute,
      );
      while (!candidate.isAfter(now)) {
        candidate = candidate.add(const Duration(days: 1));
      }
      return candidate;
    }

    if (task.repeatType == TaskRepeatType.weekly) {
      final days = task.repeatDays.isEmpty
          ? <int>[task.dueAt.weekday]
          : task.repeatDays;
      for (int offset = 0; offset <= 14; offset++) {
        final day = now.add(Duration(days: offset));
        final weekday = day.weekday;
        if (!days.contains(weekday)) {
          continue;
        }

        final candidate = DateTime(
          day.year,
          day.month,
          day.day,
          dueHour,
          dueMinute,
        );

        if (candidate.isAfter(now)) {
          return candidate;
        }
      }
    }

    return now.add(const Duration(days: 1));
  }
}
