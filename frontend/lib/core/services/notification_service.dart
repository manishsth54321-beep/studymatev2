import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/assignment.dart';

/// Local notification manager for StudyMate 24-hour deadline reminders.
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const String _channelId = 'studymate_deadlines_24h';
  static const String _channelName = '24-Hour Deadline Reminders';
  static const String _channelDescription =
      'Alerts for incomplete assignments due within the next 24 hours.';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const settings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );

    try {
      await _plugin.initialize(settings);

      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: _channelDescription,
          importance: Importance.high,
        ),
      );
      await androidPlugin?.requestNotificationsPermission();
      _initialized = true;
    } catch (_) {
      // Safely ignore on unsupported platforms (e.g. desktop/web tests).
    }
  }

  /// Returns incomplete assignments due within the next 24 hours (including
  /// overdue tasks if [includeOverdue] is true).
  List<Assignment> findDueWithin24Hours(
    List<Assignment> assignments, {
    bool includeOverdue = false,
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final cutoff = current.add(const Duration(hours: 24));

    return assignments.where((a) {
      if (a.isCompleted || a.dueDate == null) return false;
      final due = a.dueDate!;
      if (due.isAfter(cutoff)) return false;
      if (!includeOverdue && due.isBefore(current)) return false;
      return true;
    }).toList()
      ..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
  }

  /// Checks [assignments] for tasks due within 24 hours and triggers local
  /// notifications. Deduplicates per assignment per day unless [forceNotify]
  /// is true.
  Future<int> checkAndNotify24HourDeadlines(
    List<Assignment> assignments, {
    bool forceNotify = false,
  }) async {
    if (!_initialized) {
      await initialize();
    }

    final now = DateTime.now();
    final urgentTasks = findDueWithin24Hours(
      assignments,
      includeOverdue: false,
      now: now,
    );

    if (urgentTasks.isEmpty) return 0;

    final prefs = await SharedPreferences.getInstance();
    final todayKey = 'notified_24h_${DateFormat('yyyy-MM-dd').format(now)}';
    final alreadyNotified =
        (prefs.getStringList(todayKey) ?? <String>[]).toSet();

    int sentCount = 0;
    const notificationDetails = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );

    for (final task in urgentTasks) {
      final idStr = task.id.toString();
      if (!forceNotify && alreadyNotified.contains(idStr)) {
        continue;
      }

      final remaining = task.dueDate!.difference(now);
      final hoursLeft = remaining.inHours;
      final minsLeft = remaining.inMinutes % 60;
      final timeLeftText = hoursLeft > 0
          ? '${hoursLeft}h ${minsLeft}m left'
          : '${remaining.inMinutes.clamp(1, 59)}m left';

      final subjectPrefix =
          task.subjectName != null ? '[${task.subjectName}] ' : '';
      final dueLabel = DateFormat('MMM d, h:mm a').format(task.dueDate!);

      try {
        await _plugin.show(
          task.id,
          'Deadline in < 24h: $subjectPrefix${task.title}',
          'Due $dueLabel ($timeLeftText) • Est. ${task.estimatedHours.toStringAsFixed(1)}h',
          notificationDetails,
        );
        alreadyNotified.add(idStr);
        sentCount++;
      } catch (_) {
        // Ignore platform delivery errors gracefully.
      }
    }

    if (sentCount > 0) {
      await prefs.setStringList(todayKey, alreadyNotified.toList());
    }

    return sentCount;
  }
}
