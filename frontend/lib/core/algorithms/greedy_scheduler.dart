import '../../data/models/assignment.dart';
import 'min_heap_priority.dart';

/// Represents a single non-overlapping study interval allocated on a specific day.
class StudyBlock {
  final Assignment assignment;
  final DateTime date;
  final DateTime startTime;
  final DateTime endTime;

  const StudyBlock({
    required this.assignment,
    required this.date,
    required this.startTime,
    required this.endTime,
  });

  int get durationMinutes => endTime.difference(startTime).inMinutes;

  double get durationHours => durationMinutes / 60.0;
}

/// Represents an assignment flagged as at-risk because it is overdue or
/// cannot fit all required study hours before its `dueDate`.
class AtRiskAssignment {
  final Assignment assignment;
  final double unscheduledHours;
  final bool isOverdue;

  const AtRiskAssignment({
    required this.assignment,
    required this.unscheduledHours,
    required this.isOverdue,
  });
}

/// Output of the [GreedyStudyPlanner] containing all scheduled non-overlapping
/// intervals, any unscheduled hours, and the flagged at-risk assignments.
class ScheduleResult {
  final List<StudyBlock> blocks;
  final Map<int, double> unscheduledHoursByAssignmentId;
  final List<AtRiskAssignment> atRiskAssignments;

  const ScheduleResult({
    required this.blocks,
    required this.unscheduledHoursByAssignmentId,
    this.atRiskAssignments = const [],
  });

  double get totalScheduledHours =>
      blocks.fold<double>(0.0, (sum, block) => sum + block.durationHours);

  bool get hasUnscheduledWork => unscheduledHoursByAssignmentId.isNotEmpty;

  bool isAtRisk(int assignmentId) =>
      unscheduledHoursByAssignmentId.containsKey(assignmentId);
}

/// Pure Dart Greedy Study-Slot Interval Scheduler.
///
/// Allocates non-overlapping daily study intervals before each assignment's
/// `dueDate` using an Earliest Deadline First (EDF) greedy choice strategy:
///   1. Filter out completed tasks and zero-hour tasks.
///   2. Sort incomplete tasks greedily by earliest `dueDate` (then higher
///      urgency and larger workload).
///   3. Walk available daily time windows `[dailyStartHour, dailyEndHour]`
///      capped by `dailyMaxHours` per day, placing contiguous blocks of at most
///      `maxBlockHours` separated by `breakMinutes` so intervals on the same day
///      never overlap (`prev.endTime <= next.startTime`).
///   4. Never schedules a block after an assignment's `dueDate`.
///
/// Complexity Summary (where N = assignments, D = planning horizon days,
/// B = generated study blocks):
/// - Sorting tasks by EDF      : Time O(N log N)
/// - Greedy interval allocation: Time O(N * D + B)
/// - Total Time Complexity     : O(N log N + N * D + B)
/// - Space Complexity          : O(N + D + B)
class GreedyStudyPlanner {
  final double dailyMaxHours;
  final int dailyStartHour;
  final int dailyEndHour;
  final int breakMinutes;
  final double maxBlockHours;
  final int horizonDays;

  const GreedyStudyPlanner({
    this.dailyMaxHours = 4.0,
    this.dailyStartHour = 9,
    this.dailyEndHour = 22,
    this.breakMinutes = 15,
    this.maxBlockHours = 2.0,
    this.horizonDays = 21,
  });

  /// Generates non-overlapping daily study blocks for [assignments] starting
  /// from [referenceTime] (defaults to `DateTime.now()`).
  ScheduleResult generateSchedule(
    List<Assignment> assignments, {
    DateTime? referenceTime,
  }) {
    final now = referenceTime ?? DateTime.now();

    // Step 1: Filter incomplete assignments with positive estimated hours. O(N)
    final pendingTasks = assignments
        .where((a) => !a.isCompleted && a.estimatedHours > 0)
        .toList();

    // Step 2: Greedy EDF ordering (earliest deadline first). O(N log N)
    pendingTasks.sort((a, b) {
      final dueA = a.dueDate;
      final dueB = b.dueDate;
      if (dueA != null && dueB != null) {
        final cmp = dueA.compareTo(dueB);
        if (cmp != 0) return cmp;
      } else if (dueA != null && dueB == null) {
        return -1;
      } else if (dueA == null && dueB != null) {
        return 1;
      }

      final urgA = AssignmentMinHeap.computeUrgency(a, now: now).index;
      final urgB = AssignmentMinHeap.computeUrgency(b, now: now).index;
      if (urgA != urgB) return urgA.compareTo(urgB);

      return b.estimatedHours.compareTo(a.estimatedHours);
    });

    final startDay = DateTime(now.year, now.month, now.day);
    final dailyMaxMinutes = (dailyMaxHours * 60).round();

    // Per-day greedy state: next free start cursor and remaining daily budget.
    final nextCursorByDay = <int, DateTime>{};
    final usedMinutesByDay = <int, int>{};

    for (int d = 0; d < horizonDays; d++) {
      final day = startDay.add(Duration(days: d));
      final windowStart =
          DateTime(day.year, day.month, day.day, dailyStartHour, 0);
      final windowEnd = DateTime(day.year, day.month, day.day, dailyEndHour, 0);

      DateTime cursor = windowStart;
      if (d == 0) {
        final roundedNow = _roundUpToQuarterHour(now);
        if (roundedNow.isAfter(cursor)) {
          cursor = roundedNow;
        }
      }
      if (cursor.isAfter(windowEnd)) {
        cursor = windowEnd;
      }

      nextCursorByDay[d] = cursor;
      usedMinutesByDay[d] = 0;
    }

    final blocks = <StudyBlock>[];
    final unscheduled = <int, double>{};
    final atRisk = <AtRiskAssignment>[];
    final maxBlockMinutes = (maxBlockHours * 60).round().clamp(30, 240).toInt();

    // Step 3: Greedily allocate intervals into earliest non-overlapping slots
    // strictly before each assignment's due_date. O(N * D + B)
    for (final task in pendingTasks) {
      int remainingMinutes = (task.estimatedHours * 60).round();
      if (remainingMinutes <= 0) continue;

      for (int d = 0; d < horizonDays && remainingMinutes > 0; d++) {
        final day = startDay.add(Duration(days: d));
        final dayEnd = DateTime(day.year, day.month, day.day, dailyEndHour, 0);

        final used = usedMinutesByDay[d] ?? 0;
        final budgetLeft = dailyMaxMinutes - used;
        if (budgetLeft <= 0) continue;

        final cursor = nextCursorByDay[d]!;
        if (!cursor.isBefore(dayEnd)) continue;

        // Enforce deadline boundary: block must finish before dueDate.
        DateTime effectiveEnd = dayEnd;
        if (task.dueDate != null) {
          if (!cursor.isBefore(task.dueDate!)) {
            break; // Subsequent days are also past due_date.
          }
          if (task.dueDate!.isBefore(effectiveEnd)) {
            effectiveEnd = task.dueDate!;
          }
        }

        final windowMinutesLeft = effectiveEnd.difference(cursor).inMinutes;
        if (windowMinutesLeft < 15) continue; // Skip tiny unusable fragments.

        final allocatable = _minInt(
          remainingMinutes,
          _minInt(budgetLeft, _minInt(windowMinutesLeft, maxBlockMinutes)),
        );
        if (allocatable <= 0) continue;

        final slotStart = cursor;
        final slotEnd = slotStart.add(Duration(minutes: allocatable));

        blocks.add(
          StudyBlock(
            assignment: task,
            date: day,
            startTime: slotStart,
            endTime: slotEnd,
          ),
        );

        remainingMinutes -= allocatable;
        usedMinutesByDay[d] = used + allocatable;
        nextCursorByDay[d] = slotEnd.add(Duration(minutes: breakMinutes));
      }

      if (remainingMinutes > 0) {
        final unscheduledHours =
            double.parse((remainingMinutes / 60.0).toStringAsFixed(2));
        unscheduled[task.id] = unscheduledHours;
        final overdue =
            task.dueDate != null && !task.dueDate!.isAfter(now);
        atRisk.add(
          AtRiskAssignment(
            assignment: task,
            unscheduledHours: unscheduledHours,
            isOverdue: overdue,
          ),
        );
      }
    }

    // Keep blocks strictly sorted chronologically across days.
    blocks.sort((a, b) => a.startTime.compareTo(b.startTime));

    return ScheduleResult(
      blocks: blocks,
      unscheduledHoursByAssignmentId: unscheduled,
      atRiskAssignments: atRisk,
    );
  }

  static int _minInt(int a, int b) => a < b ? a : b;

  static DateTime _roundUpToQuarterHour(DateTime dt) {
    final remainder = dt.minute % 15;
    final clean = DateTime(dt.year, dt.month, dt.day, dt.hour, dt.minute);
    if (remainder == 0 && dt.second == 0) {
      return clean;
    }
    return clean.add(Duration(minutes: 15 - remainder));
  }
}
