import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'package:quiz2_crud_app/models/subtask.dart';
import 'package:quiz2_crud_app/models/task.dart';
import 'package:quiz2_crud_app/models/task_bundle.dart';

class TaskDatabase {
  TaskDatabase._();

  static final TaskDatabase instance = TaskDatabase._();

  static Database? _database;

  Future<Database> get database async {
    _database ??= await _open();
    return _database!;
  }

  Future<Database> _open() async {
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, 'task_manager.db');

    return openDatabase(
      path,
      version: 1,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE tasks (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            title TEXT NOT NULL,
            description TEXT NOT NULL,
            category TEXT NOT NULL,
            due_at TEXT NOT NULL,
            repeat_type TEXT NOT NULL,
            repeat_days TEXT NOT NULL,
            is_completed INTEGER NOT NULL DEFAULT 0,
            notifications_enabled INTEGER NOT NULL DEFAULT 1,
            notification_sound TEXT NOT NULL,
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE subtasks (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            task_id INTEGER NOT NULL,
            title TEXT NOT NULL,
            is_completed INTEGER NOT NULL DEFAULT 0,
            FOREIGN KEY(task_id) REFERENCES tasks(id) ON DELETE CASCADE
          )
        ''');
      },
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
  }

  Future<List<TaskBundle>> fetchTaskBundles() async {
    final db = await database;
    final taskRows = await db.query('tasks', orderBy: 'due_at ASC');

    final bundles = <TaskBundle>[];
    for (final row in taskRows) {
      final task = Task.fromMap(row);
      final subtaskRows = await db.query(
        'subtasks',
        where: 'task_id = ?',
        whereArgs: [task.id],
        orderBy: 'id ASC',
      );

      bundles.add(
        TaskBundle(
          task: task,
          subtasks: subtaskRows.map(SubTask.fromMap).toList(),
        ),
      );
    }

    return bundles;
  }

  Future<int> insertTask(Task task, List<String> subtasks) async {
    final db = await database;

    return db.transaction((txn) async {
      final taskId = await txn.insert('tasks', task.toMap());
      for (final title in subtasks.where((text) => text.trim().isNotEmpty)) {
        await txn.insert(
          'subtasks',
          SubTask(
            taskId: taskId,
            title: title.trim(),
            isCompleted: false,
          ).toMap(),
        );
      }
      return taskId;
    });
  }

  Future<void> updateTask(Task task, List<String> subtasks) async {
    final db = await database;

    await db.transaction((txn) async {
      await txn.update(
        'tasks',
        task.toMap(),
        where: 'id = ?',
        whereArgs: [task.id],
      );

      await txn.delete('subtasks', where: 'task_id = ?', whereArgs: [task.id]);

      for (final title in subtasks.where((text) => text.trim().isNotEmpty)) {
        await txn.insert(
          'subtasks',
          SubTask(
            taskId: task.id!,
            title: title.trim(),
            isCompleted: false,
          ).toMap(),
        );
      }
    });
  }

  Future<void> deleteTask(int taskId) async {
    final db = await database;
    await db.delete('tasks', where: 'id = ?', whereArgs: [taskId]);
  }

  Future<void> setTaskCompleted(int taskId, bool value) async {
    final db = await database;
    await db.update(
      'tasks',
      {
        'is_completed': value ? 1 : 0,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [taskId],
    );

    if (!value) {
      await db.update(
        'subtasks',
        {'is_completed': 0},
        where: 'task_id = ?',
        whereArgs: [taskId],
      );
    }
  }

  Future<void> setSubTaskCompleted(int subTaskId, bool value) async {
    final db = await database;
    await db.update(
      'subtasks',
      {'is_completed': value ? 1 : 0},
      where: 'id = ?',
      whereArgs: [subTaskId],
    );
  }

  Future<void> setTaskDueDate(int taskId, DateTime dueAt) async {
    final db = await database;
    await db.update(
      'tasks',
      {
        'due_at': dueAt.toIso8601String(),
        'is_completed': 0,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [taskId],
    );

    await db.update(
      'subtasks',
      {'is_completed': 0},
      where: 'task_id = ?',
      whereArgs: [taskId],
    );
  }
}
