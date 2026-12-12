import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/algorithms/min_heap_priority.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/assignment.dart';
import '../../data/models/study_session.dart';
import '../../data/models/subject.dart';

/// StudyMate Dashboard showing:
/// - #1 urgent task from [AssignmentMinHeap.peek()]
/// - Assignment completion progress bar
/// - [fl_chart] subject-wise study hours bar chart
/// - 48-hour upcoming deadlines
class DashboardScreen extends StatelessWidget {
  final String userName;
  final List<SubjectModel> subjects;
  final List<Assignment> assignments;
  final List<StudySession> studySessions;
  final Future<void> Function() onRefresh;
  final void Function(Assignment assignment) onStartTimerForAssignment;
  final Future<void> Function(Assignment assignment) onMarkCompleted;
  final VoidCallback onOpenAssignments;

  const DashboardScreen({
    super.key,
    required this.userName,
    required this.subjects,
    required this.assignments,
    required this.studySessions,
    required this.onRefresh,
    required this.onStartTimerForAssignment,
    required this.onMarkCompleted,
    required this.onOpenAssignments,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    // Build Binary Min-Heap of incomplete assignments for O(1) peek().
    final heap = AssignmentMinHeap(referenceTime: now);
    heap.buildHeap(assignments, excludeCompleted: true, referenceTime: now);
    final topUrgent = heap.peek();
    final sortedActive = heap.toSortedList();

    // Completion progress stats
    final totalCount = assignments.length;
    final completedCount = assignments.where((a) => a.isCompleted).length;
    final completionRate = totalCount == 0 ? 0.0 : completedCount / totalCount;

    // 48-hour upcoming deadlines (plus overdue tasks so nothing slips)
    final cutoff48h = now.add(const Duration(hours: 48));
    final upcoming48h = sortedActive.where((a) {
      if (a.dueDate == null) return false;
      return !a.dueDate!.isAfter(cutoff48h);
    }).toList();

    return RefreshIndicator(
      color: AppTheme.warmAmber,
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          _buildGreetingBanner(userName, sortedActive.length, upcoming48h.length),
          const SizedBox(height: 16),
          _buildTopUrgentCard(context, topUrgent, now),
          const SizedBox(height: 16),
          _buildCompletionCard(completedCount, totalCount, completionRate),
          const SizedBox(height: 16),
          _buildStudyHoursChartCard(),
          const SizedBox(height: 16),
          _build48HourDeadlinesSection(upcoming48h, now),
        ],
      ),
    );
  }

  Widget _buildGreetingBanner(
    String name,
    int activeCount,
    int urgent48hCount,
  ) {
    final firstName = name.trim().isEmpty ? 'Student' : name.trim().split(' ').first;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppTheme.deepNavy, Color(0xFF334155)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hello, $firstName',
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  activeCount == 0
                      ? 'All caught up! Add an assignment to plan ahead.'
                      : '$activeCount active tasks • $urgent48hCount due within 48h',
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFFCBD5E1),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.warmAmber.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.bolt_rounded,
              color: AppTheme.warmAmber,
              size: 28,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopUrgentCard(
    BuildContext context,
    Assignment? topUrgent,
    DateTime now,
  ) {
    if (topUrgent == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFD1FAE5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.check_circle_outline_rounded,
                  color: AppTheme.lowEmerald,
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '#1 Urgent Task',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textMuted,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'No pending assignments right now.',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.deepNavy,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final urgency = AssignmentMinHeap.computeUrgency(topUrgent, now: now);
    final subjectColor = parseHexColor(topUrgent.subjectColor);

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: urgencyColor(urgency).withValues(alpha: 0.45),
          width: 1.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.priority_high_rounded,
                  size: 18,
                  color: AppTheme.warmAmber,
                ),
                const SizedBox(width: 6),
                const Text(
                  '#1 URGENT TASK (MIN-HEAP PEEK)',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.warmAmber,
                    letterSpacing: 0.6,
                  ),
                ),
                const Spacer(),
                UrgencyBadge(level: urgency),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              topUrgent.title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppTheme.deepNavy,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (topUrgent.subjectName != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: subjectColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      topUrgent.subjectName!,
                      style: TextStyle(
                        color: subjectColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.schedule_rounded,
                      size: 15,
                      color: AppTheme.textMuted,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      formatRelativeDeadline(topUrgent.dueDate, now: now),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: urgency == UrgencyLevel.overdue
                            ? AppTheme.overdueRed
                            : AppTheme.deepNavy,
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.hourglass_bottom_rounded,
                      size: 15,
                      color: AppTheme.textMuted,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${topUrgent.estimatedHours.toStringAsFixed(1)}h est.',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => onStartTimerForAssignment(topUrgent),
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: const Text('Focus Timer'),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: () => onMarkCompleted(topUrgent),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.deepNavy,
                    side: const BorderSide(color: AppTheme.borderLight),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: const Text('Done'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompletionCard(
    int completed,
    int total,
    double rate,
  ) {
    final pct = (rate * 100).round();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'Assignment Completion',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.deepNavy,
                  ),
                ),
                const Spacer(),
                Text(
                  '$pct%',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.warmAmber,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: rate,
                minHeight: 10,
                backgroundColor: const Color(0xFFE2E8F0),
                valueColor: const AlwaysStoppedAnimation<Color>(
                  AppTheme.warmAmber,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '$completed of $total assignments completed',
              style: const TextStyle(
                fontSize: 13,
                color: AppTheme.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStudyHoursChartCard() {
    final entries = <_SubjectHoursEntry>[];
    final minutesBySubjectId = <int, int>{};
    int uncategorizedMinutes = 0;

    for (final session in studySessions) {
      if (session.subjectId != null) {
        minutesBySubjectId[session.subjectId!] =
            (minutesBySubjectId[session.subjectId!] ?? 0) +
                session.durationMinutes;
      } else {
        uncategorizedMinutes += session.durationMinutes;
      }
    }

    for (final subject in subjects) {
      final mins = minutesBySubjectId[subject.id] ?? subject.totalStudyMinutes;
      entries.add(
        _SubjectHoursEntry(
          label: (subject.code != null && subject.code!.trim().isNotEmpty)
              ? subject.code!.trim()
              : subject.name,
          fullName: subject.name,
          hours: mins / 60.0,
          color: parseHexColor(subject.color),
        ),
      );
    }

    // Include any session referencing a subject not in the subjects list.
    final knownIds = subjects.map((s) => s.id).toSet();
    final extraById = <int, _SubjectHoursEntry>{};
    for (final session in studySessions) {
      final sid = session.subjectId;
      if (sid != null && !knownIds.contains(sid)) {
        final prev = extraById[sid];
        final addHours = session.durationMinutes / 60.0;
        extraById[sid] = _SubjectHoursEntry(
          label: session.subjectName ?? 'Sub #$sid',
          fullName: session.subjectName ?? 'Subject #$sid',
          hours: (prev?.hours ?? 0.0) + addHours,
          color: parseHexColor(session.subjectColor),
        );
      }
    }
    entries.addAll(extraById.values);

    if (uncategorizedMinutes > 0) {
      entries.add(
        _SubjectHoursEntry(
          label: 'General',
          fullName: 'General Study',
          hours: uncategorizedMinutes / 60.0,
          color: AppTheme.warmAmber,
        ),
      );
    }

    // Sort highest study hours first and display up to 7 subjects cleanly.
    entries.sort((a, b) => b.hours.compareTo(a.hours));
    final displayed = entries.take(7).toList();
    final totalLoggedHours =
        entries.fold<double>(0.0, (sum, item) => sum + item.hours);
    final maxObserved =
        displayed.fold<double>(0.0, (m, item) => math.max(m, item.hours));
    final maxY = math.max(2.0, (maxObserved * 1.25).ceilToDouble());

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Study Hours by Subject',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.deepNavy,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Subject-wise totals from logged sessions',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.amberSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${totalLoggedHours.toStringAsFixed(1)}h total',
                    style: const TextStyle(
                      color: AppTheme.warmAmber,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (displayed.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Text(
                    'Add subjects and log study sessions to see subject-wise totals.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.textMuted),
                  ),
                ),
              )
            else
              SizedBox(
                height: 200,
                child: BarChart(
                  BarChartData(
                    maxY: maxY,
                    alignment: BarChartAlignment.spaceAround,
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      horizontalInterval: math.max(1.0, maxY / 4),
                      getDrawingHorizontalLine: (_) => const FlLine(
                        color: AppTheme.borderLight,
                        strokeWidth: 1,
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    barTouchData: BarTouchData(
                      enabled: true,
                      touchTooltipData: BarTouchTooltipData(
                        getTooltipColor: (_) => AppTheme.deepNavy,
                        getTooltipItem: (group, groupIndex, rod, rodIndex) {
                          final item = displayed[group.x];
                          return BarTooltipItem(
                            '${item.fullName}\n${rod.toY.toStringAsFixed(1)} hrs',
                            const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          );
                        },
                      ),
                    ),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 34,
                          interval: math.max(1.0, maxY / 4),
                          getTitlesWidget: (value, meta) => Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Text(
                              '${value.toStringAsFixed(0)}h',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppTheme.textMuted,
                              ),
                            ),
                          ),
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 32,
                          getTitlesWidget: (value, meta) {
                            final idx = value.toInt();
                            if (idx < 0 || idx >= displayed.length) {
                              return const SizedBox.shrink();
                            }
                            final raw = displayed[idx].label;
                            final short = raw.length > 8
                                ? '${raw.substring(0, 7)}…'
                                : raw;
                            return Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                short,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.deepNavy,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    barGroups: List.generate(displayed.length, (i) {
                      final entry = displayed[i];
                      return BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: entry.hours,
                            width: 22,
                            color: entry.color,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(6),
                            ),
                            backDrawRodData: BackgroundBarChartRodData(
                              show: true,
                              toY: maxY,
                              color: const Color(0xFFF1F5F9),
                            ),
                          ),
                        ],
                      );
                    }),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _build48HourDeadlinesSection(
    List<Assignment> upcoming48h,
    DateTime now,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.alarm_rounded,
                  color: AppTheme.warmAmber,
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    '48-Hour Upcoming Deadlines',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.deepNavy,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: onOpenAssignments,
                  child: const Text('View All'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (upcoming48h.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'No assignments due in the next 48 hours.',
                  style: TextStyle(color: AppTheme.textMuted),
                ),
              )
            else
              ...upcoming48h.map((task) {
                final urgency =
                    AssignmentMinHeap.computeUrgency(task, now: now);
                final subjectColor = parseHexColor(task.subjectColor);
                return Container(
                  margin: const EdgeInsets.only(top: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.backgroundLight,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.borderLight),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 4,
                        height: 40,
                        decoration: BoxDecoration(
                          color: subjectColor,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              task.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppTheme.deepNavy,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${task.subjectName ?? 'Subject'} • ${formatRelativeDeadline(task.dueDate, now: now)}',
                              style: TextStyle(
                                fontSize: 12,
                                color: urgency == UrgencyLevel.overdue
                                    ? AppTheme.overdueRed
                                    : AppTheme.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      UrgencyBadge(level: urgency),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _SubjectHoursEntry {
  final String label;
  final String fullName;
  final double hours;
  final Color color;

  const _SubjectHoursEntry({
    required this.label,
    required this.fullName,
    required this.hours,
    required this.color,
  });
}
