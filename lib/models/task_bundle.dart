import 'package:quiz2_crud_app/models/subtask.dart';
import 'package:quiz2_crud_app/models/task.dart';

class TaskBundle {
  const TaskBundle({required this.task, required this.subtasks});

  final Task task;
  final List<SubTask> subtasks;

  double get progress {
    if (subtasks.isEmpty) {
      return task.isCompleted ? 1.0 : 0.0;
    }

    final completed = subtasks.where((subtask) => subtask.isCompleted).length;
    return completed / subtasks.length;
  }
}
