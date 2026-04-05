enum TaskRepeatType { none, daily, weekly }

extension TaskRepeatTypeX on TaskRepeatType {
  String get dbValue {
    switch (this) {
      case TaskRepeatType.none:
        return 'none';
      case TaskRepeatType.daily:
        return 'daily';
      case TaskRepeatType.weekly:
        return 'weekly';
    }
  }

  static TaskRepeatType fromDb(String value) {
    switch (value) {
      case 'daily':
        return TaskRepeatType.daily;
      case 'weekly':
        return TaskRepeatType.weekly;
      default:
        return TaskRepeatType.none;
    }
  }
}

class Task {
  const Task({
    this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.dueAt,
    required this.repeatType,
    required this.repeatDays,
    required this.isCompleted,
    required this.notificationsEnabled,
    required this.notificationSound,
    required this.createdAt,
    required this.updatedAt,
  });

  final int? id;
  final String title;
  final String description;
  final String category;
  final DateTime dueAt;
  final TaskRepeatType repeatType;
  final List<int> repeatDays;
  final bool isCompleted;
  final bool notificationsEnabled;
  final String notificationSound;
  final DateTime createdAt;
  final DateTime updatedAt;

  Task copyWith({
    int? id,
    String? title,
    String? description,
    String? category,
    DateTime? dueAt,
    TaskRepeatType? repeatType,
    List<int>? repeatDays,
    bool? isCompleted,
    bool? notificationsEnabled,
    String? notificationSound,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Task(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      dueAt: dueAt ?? this.dueAt,
      repeatType: repeatType ?? this.repeatType,
      repeatDays: repeatDays ?? this.repeatDays,
      isCompleted: isCompleted ?? this.isCompleted,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      notificationSound: notificationSound ?? this.notificationSound,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'category': category,
      'due_at': dueAt.toIso8601String(),
      'repeat_type': repeatType.dbValue,
      'repeat_days': repeatDays.join(','),
      'is_completed': isCompleted ? 1 : 0,
      'notifications_enabled': notificationsEnabled ? 1 : 0,
      'notification_sound': notificationSound,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory Task.fromMap(Map<String, Object?> map) {
    final repeatRaw = (map['repeat_days'] as String? ?? '').trim();
    final parsedDays = repeatRaw.isEmpty
        ? <int>[]
        : repeatRaw
              .split(',')
              .map((value) => int.tryParse(value))
              .whereType<int>()
              .toList();

    return Task(
      id: map['id'] as int?,
      title: map['title'] as String,
      description: map['description'] as String,
      category: map['category'] as String,
      dueAt: DateTime.parse(map['due_at'] as String),
      repeatType: TaskRepeatTypeX.fromDb(map['repeat_type'] as String),
      repeatDays: parsedDays,
      isCompleted: (map['is_completed'] as int) == 1,
      notificationsEnabled: (map['notifications_enabled'] as int) == 1,
      notificationSound: map['notification_sound'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }
}
