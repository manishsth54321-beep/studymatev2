import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/algorithms/greedy_scheduler.dart';
import '../../core/algorithms/min_heap_priority.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/assignment.dart';
import '../../data/models/study_session.dart';
import '../../data/models/subject.dart';
import '../../core/network/api_exception.dart';
import '../../data/api_service.dart';

/// Smart Study Planner & Focus Timer screen combining:
/// - Interactive Study Timer (Start / Pause / Reset / Save to `study_sessions`)
/// - [GreedyStudyPlanner] non-overlapping daily study schedule before `due_date`
/// - Recent study sessions history
class PlannerTimerScreen extends StatefulWidget {
  final ApiService apiService;
  final List<Assignment> assignments;
  final List<SubjectModel> subjects;
  final List<StudySession> studySessions;
  final Assignment? initialAssignment;
  final Future<void> Function() onSessionSaved;

  const PlannerTimerScreen({
    super.key,
    required this.apiService,
    required this.assignments,
    required this.subjects,
    required this.studySessions,
    this.initialAssignment,
    required this.onSessionSaved,
  });

  @override
  State<PlannerTimerScreen> createState() => _PlannerTimerScreenState();
}

class _PlannerTimerScreenState extends State<PlannerTimerScreen> {
  final TextEditingController _notesController = TextEditingController();

  double _dailyMaxHours = 4.0;
  int? _selectedAssignmentId;
  int? _selectedSubjectId;

  // Timer state
  Timer? _ticker;
  bool _isRunning = false;
  int _elapsedSeconds = 0;
  DateTime? _sessionStartedAt;
  bool _savingSession = false;

  @override
  void initState() {
    super.initState();
    _syncInitialSelection();
  }

  @override
  void didUpdateWidget(covariant PlannerTimerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialAssignment != null &&
        widget.initialAssignment?.id != oldWidget.initialAssignment?.id) {
      _selectedAssignmentId = widget.initialAssignment!.id;
      _selectedSubjectId = widget.initialAssignment!.subjectId;
    }
  }

  void _syncInitialSelection() {
    if (widget.initialAssignment != null) {
      _selectedAssignmentId = widget.initialAssignment!.id;
      _selectedSubjectId = widget.initialAssignment!.subjectId;
      return;
    }
    final active = widget.assignments.where((a) => !a.isCompleted).toList();
    if (active.isNotEmpty) {
      _selectedAssignmentId = active.first.id;
      _selectedSubjectId = active.first.subjectId;
    } else if (widget.subjects.isNotEmpty) {
      _selectedSubjectId = widget.subjects.first.id;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _notesController.dispose();
    super.dispose();
  }

  void _startTimer() {
    if (_isRunning) return;
    _sessionStartedAt ??= DateTime.now();
    setState(() => _isRunning = true);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _elapsedSeconds++);
    });
  }

  void _pauseTimer() {
    _ticker?.cancel();
    setState(() => _isRunning = false);
  }

  void _resetTimer() {
    _ticker?.cancel();
    setState(() {
      _isRunning = false;
      _elapsedSeconds = 0;
      _sessionStartedAt = null;
    });
  }

  void _loadAssignmentIntoTimer(Assignment assignment) {
    setState(() {
      _selectedAssignmentId = assignment.id;
      _selectedSubjectId = assignment.subjectId;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Loaded "${assignment.title}" into timer'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Assignment? _findAssignmentById(List<Assignment> list, int? id) {
    if (id == null) return null;
    for (final item in list) {
      if (item.id == id) return item;
    }
    return null;
  }

  Future<void> _saveSession() async {
    if (_elapsedSeconds <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Start the timer first before saving a study session.'),
        ),
      );
      return;
    }

    _pauseTimer();

    final computedMinutes = math.max(1, (_elapsedSeconds / 60).ceil());
    final minutesCtrl = TextEditingController(text: computedMinutes.toString());

    final confirmedMinutes = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save Study Session'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Elapsed time: ${_formatClock(_elapsedSeconds)}',
              style: const TextStyle(color: AppTheme.textMuted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: minutesCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Duration to log (minutes)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final parsed = int.tryParse(minutesCtrl.text.trim());
              if (parsed == null || parsed <= 0) return;
              Navigator.of(ctx).pop(parsed);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    // showModalBottomSheet/showDialog return as soon as the route is popped, while it is
    // still animating out. Dispose after the animation so the TextFields never use a
    // disposed controller (that caused the red "_dependents.isEmpty" screen).
    Future<void>.delayed(const Duration(milliseconds: 600), minutesCtrl.dispose);
    if (confirmedMinutes == null) return;

    setState(() => _savingSession = true);
    try {
      final selectedAssignment =
          _findAssignmentById(widget.assignments, _selectedAssignmentId);

      final endedAt = DateTime.now();
      final startedAt = _sessionStartedAt ??
          endedAt.subtract(Duration(minutes: confirmedMinutes));

      await widget.apiService.studySessions.create(
        subjectId: selectedAssignment?.subjectId ?? _selectedSubjectId,
        assignmentId: selectedAssignment?.id,
        title: selectedAssignment?.title ?? 'Focused Study Session',
        durationMinutes: confirmedMinutes,
        startedAt: startedAt,
        endedAt: endedAt,
        notes: _notesController.text,
      );

      _notesController.clear();
      _resetTimer();
      await widget.onSessionSaved();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Logged $confirmedMinutes min study session!'),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) {
        setState(() => _savingSession = false);
      }
    }
  }

  Future<void> _deleteSession(StudySession session) async {
    try {
      await widget.apiService.studySessions.delete(session.id);
      await widget.onSessionSaved();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  String _formatClock(int totalSeconds) {
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      final hh = hours.toString().padLeft(2, '0');
      return '$hh:$mm:$ss';
    }
    return '$mm:$ss';
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final planner = GreedyStudyPlanner(dailyMaxHours: _dailyMaxHours);
    final schedule = planner.generateSchedule(
      widget.assignments,
      referenceTime: now,
    );

    // Group non-overlapping blocks by date key.
    final blocksByDate = <String, List<StudyBlock>>{};
    for (final block in schedule.blocks) {
      final key = DateFormat('yyyy-MM-dd').format(block.date);
      blocksByDate.putIfAbsent(key, () => []).add(block);
    }

    final activeAssignments =
        widget.assignments.where((a) => !a.isCompleted).toList();
    final validAssignmentId =
        activeAssignments.any((a) => a.id == _selectedAssignmentId)
            ? _selectedAssignmentId
            : null;
    final validSubjectId =
        widget.subjects.any((s) => s.id == _selectedSubjectId)
            ? _selectedSubjectId
            : null;

    return RefreshIndicator(
      color: AppTheme.warmAmber,
      onRefresh: widget.onSessionSaved,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          _buildTimerCard(activeAssignments, validAssignmentId, validSubjectId),
          const SizedBox(height: 18),
          _buildGreedyPlannerSection(schedule, blocksByDate, now),
          const SizedBox(height: 18),
          _buildRecentSessionsSection(),
        ],
      ),
    );
  }

  Widget _buildTimerCard(
    List<Assignment> activeAssignments,
    int? validAssignmentId,
    int? validSubjectId,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppTheme.deepNavy, AppTheme.slateDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.timer_rounded,
                color: AppTheme.warmAmber,
                size: 20,
              ),
              const SizedBox(width: 8),
              const Text(
                'FOCUS STUDY TIMER',
                style: TextStyle(
                  color: AppTheme.warmAmber,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _isRunning
                      ? AppTheme.lowEmerald.withValues(alpha: 0.2)
                      : Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  _isRunning ? 'ACTIVE' : 'PAUSED',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: _isRunning
                        ? const Color(0xFF6EE7B7)
                        : const Color(0xFFCBD5E1),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            _formatClock(_elapsedSeconds),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 48,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<int?>(
            key: ValueKey('assign_$validAssignmentId'),
            initialValue: validAssignmentId,
            dropdownColor: AppTheme.deepNavy,
            style: const TextStyle(color: Colors.white, fontSize: 14),
            decoration: InputDecoration(
              labelText: 'Linked Assignment (optional)',
              labelStyle: const TextStyle(color: Color(0xFFCBD5E1)),
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.08),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: Colors.white.withValues(alpha: 0.16),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppTheme.warmAmber),
              ),
            ),
            items: [
              const DropdownMenuItem<int?>(
                value: null,
                child: Text('General Study (No specific task)'),
              ),
              ...activeAssignments.map(
                (a) => DropdownMenuItem<int?>(
                  value: a.id,
                  child: Text(
                    a.title,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
            onChanged: (val) {
              setState(() {
                _selectedAssignmentId = val;
                final found = _findAssignmentById(activeAssignments, val);
                if (found != null) {
                  _selectedSubjectId = found.subjectId;
                }
              });
            },
          ),
          if (validAssignmentId == null && widget.subjects.isNotEmpty) ...[
            const SizedBox(height: 10),
            DropdownButtonFormField<int?>(
              key: ValueKey('subj_$validSubjectId'),
              initialValue: validSubjectId,
              dropdownColor: AppTheme.deepNavy,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: InputDecoration(
                labelText: 'Subject (optional)',
                labelStyle: const TextStyle(color: Color(0xFFCBD5E1)),
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.08),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                ),
              ),
              items: [
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text('None'),
                ),
                ...widget.subjects.map(
                  (s) => DropdownMenuItem<int?>(
                    value: s.id,
                    child: Text(s.name),
                  ),
                ),
              ],
              onChanged: (val) => setState(() => _selectedSubjectId = val),
            ),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: _notesController,
            style: const TextStyle(color: Colors.white, fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Session notes (optional)...',
              hintStyle: const TextStyle(color: Color(0xFF94A3B8)),
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.08),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: Colors.white.withValues(alpha: 0.16),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppTheme.warmAmber),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _isRunning ? _pauseTimer : _startTimer,
                  icon: Icon(
                    _isRunning
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                  ),
                  label: Text(_isRunning ? 'Pause' : 'Start'),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                onPressed: _elapsedSeconds > 0 ? _resetTimer : null,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(
                    color: Colors.white.withValues(alpha: 0.3),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Reset'),
              ),
              const SizedBox(width: 10),
              ElevatedButton.icon(
                onPressed: (_elapsedSeconds > 0 && !_savingSession)
                    ? _saveSession
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppTheme.deepNavy,
                ),
                icon: _savingSession
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_rounded, size: 18),
                label: const Text('Save'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGreedyPlannerSection(
    ScheduleResult schedule,
    Map<String, List<StudyBlock>> blocksByDate,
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
                  Icons.auto_awesome_rounded,
                  color: AppTheme.warmAmber,
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Greedy Smart Study Schedule',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.deepNavy,
                    ),
                  ),
                ),
                Text(
                  '${schedule.totalScheduledHours.toStringAsFixed(1)}h planned',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.warmAmber,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Non-overlapping daily study intervals allocated before each due date.',
              style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Text(
                  'Daily Limit:',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.deepNavy,
                  ),
                ),
                Expanded(
                  child: Slider(
                    value: _dailyMaxHours,
                    min: 1.0,
                    max: 10.0,
                    divisions: 18,
                    activeColor: AppTheme.warmAmber,
                    label: '${_dailyMaxHours.toStringAsFixed(1)}h/day',
                    onChanged: (v) => setState(() => _dailyMaxHours = v),
                  ),
                ),
                Text(
                  '${_dailyMaxHours.toStringAsFixed(1)}h',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppTheme.deepNavy,
                  ),
                ),
              ],
            ),
            if (schedule.atRiskAssignments.isNotEmpty) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.warmAmber.withValues(alpha: 0.45),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          color: AppTheme.warmAmber,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'At-Risk Assignments (${schedule.atRiskAssignments.length})',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.deepNavy,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ...schedule.atRiskAssignments.map((risk) {
                      final reason = risk.isOverdue
                          ? 'Overdue deadline • ${risk.unscheduledHours.toStringAsFixed(1)}h unscheduled'
                          : '${risk.unscheduledHours.toStringAsFixed(1)}h cannot fit before due date';
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.overdueRed,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'AT RISK',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${risk.assignment.title} — $reason',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.deepNavy,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ],
            if (schedule.blocks.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'No upcoming study blocks to schedule. Add pending assignments with future deadlines.',
                  style: TextStyle(color: AppTheme.textMuted),
                ),
              )
            else
              ...blocksByDate.entries.map((entry) {
                final dayDate = entry.value.first.date;
                final isToday = dayDate.year == now.year &&
                    dayDate.month == now.month &&
                    dayDate.day == now.day;
                final dayLabel = isToday
                    ? 'Today • ${DateFormat('EEE, MMM d').format(dayDate)}'
                    : DateFormat('EEEE, MMM d').format(dayDate);

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 12, bottom: 8),
                      child: Text(
                        dayLabel,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: isToday
                              ? AppTheme.warmAmber
                              : AppTheme.deepNavy,
                        ),
                      ),
                    ),
                    ...entry.value.map((block) {
                      final subjectColor =
                          parseHexColor(block.assignment.subjectColor);
                      final startStr =
                          DateFormat('h:mm a').format(block.startTime);
                      final endStr =
                          DateFormat('h:mm a').format(block.endTime);
                      final urgency = AssignmentMinHeap.computeUrgency(
                        block.assignment,
                        now: now,
                      );

                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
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
                              height: 44,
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
                                    '$startStr - $endStr (${formatStudyMinutes(block.durationMinutes)})',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.warmAmber,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    block.assignment.title,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.deepNavy,
                                    ),
                                  ),
                                  if (block.assignment.subjectName != null)
                                    Text(
                                      block.assignment.subjectName!,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.textMuted,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            UrgencyBadge(level: urgency),
                            IconButton(
                              tooltip: 'Load in Timer',
                              onPressed: () =>
                                  _loadAssignmentIntoTimer(block.assignment),
                              icon: const Icon(
                                Icons.play_circle_fill_rounded,
                                color: AppTheme.deepNavy,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentSessionsSection() {
    final recent = widget.studySessions.take(10).toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Logged Study Sessions',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppTheme.deepNavy,
              ),
            ),
            const SizedBox(height: 8),
            if (recent.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  'No study sessions logged yet. Start the timer above to track your progress.',
                  style: TextStyle(color: AppTheme.textMuted),
                ),
              )
            else
              ...recent.map((session) {
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: AppTheme.amberSoft,
                    child: Icon(
                      Icons.history_edu_rounded,
                      color: AppTheme.warmAmber,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    session.assignmentTitle ??
                        session.title ??
                        session.subjectName ??
                        'Study Session',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: AppTheme.deepNavy,
                    ),
                  ),
                  subtitle: Text(
                    '${formatStudyMinutes(session.durationMinutes)} • ${DateFormat('MMM d, h:mm a').format(session.startedAt)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textMuted,
                    ),
                  ),
                  trailing: IconButton(
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: AppTheme.textMuted,
                      size: 20,
                    ),
                    onPressed: () => _deleteSession(session),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
