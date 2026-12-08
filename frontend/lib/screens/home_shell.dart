import 'package:flutter/material.dart';

import 'package:frontend/core/theme/app_theme.dart';
import 'package:frontend/core/utils/ui_helpers.dart';
import 'package:frontend/models/assignment.dart';
import 'package:frontend/models/study_session.dart';
import 'package:frontend/models/subject.dart';
import 'package:frontend/screens/assignments/assignments_screen.dart';
import 'package:frontend/screens/dashboard/dashboard_screen.dart';
import 'package:frontend/screens/planner/planner_timer_screen.dart';
import 'package:frontend/screens/subjects/subjects_screen.dart';
import 'package:frontend/services/api_service.dart';
import 'package:frontend/services/notification_service.dart';

/// Main authenticated application shell coordinating shared state across
/// Dashboard, Assignments, Smart Planner & Timer, and Subjects tabs.
class HomeShell extends StatefulWidget {
  final ApiService apiService;
  final VoidCallback onSignedOut;

  const HomeShell({
    super.key,
    required this.apiService,
    required this.onSignedOut,
  });

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _currentIndex = 0;
  bool _isLoading = true;
  String? _loadError;

  List<SubjectModel> _subjects = [];
  List<Assignment> _assignments = [];
  List<StudySession> _studySessions = [];
  Assignment? _timerTargetAssignment;

  static const List<String> _tabTitles = [
    'Dashboard',
    'Assignments',
    'Planner & Timer',
    'Subjects',
  ];

  @override
  void initState() {
    super.initState();
    _loadAllData();
  }

  Future<void> _loadAllData() async {
    setState(() {
      _isLoading = _subjects.isEmpty && _assignments.isEmpty;
      _loadError = null;
    });

    try {
      final results = await Future.wait([
        widget.apiService.getSubjects(),
        widget.apiService.getAssignments(),
        widget.apiService.getStudySessions(),
      ]);

      if (!mounted) return;
      final loadedSubjects = results[0] as List<SubjectModel>;
      final loadedAssignments = results[1] as List<Assignment>;
      final loadedSessions = results[2] as List<StudySession>;

      setState(() {
        _subjects = loadedSubjects;
        _assignments = loadedAssignments;
        _studySessions = loadedSessions;
        _isLoading = false;
      });

      // Trigger local deadline reminders for tasks due within 24 hours.
      await NotificationService.instance
          .checkAndNotify24HourDeadlines(loadedAssignments);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 401) {
        widget.onSignedOut();
        return;
      }
      setState(() {
        _isLoading = false;
        _loadError = e.message;
      });
    }
  }

  Future<void> _markAssignmentCompleted(Assignment assignment) async {
    try {
      await widget.apiService.updateAssignment(
        id: assignment.id,
        status: 'completed',
      );
      await _loadAllData();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  void _openTimerWithAssignment(Assignment assignment) {
    setState(() {
      _timerTargetAssignment = assignment;
      _currentIndex = 2;
    });
  }

  Future<void> _show24HourRemindersDialog() async {
    final dueSoon = NotificationService.instance.findDueWithin24Hours(
      _assignments,
      includeOverdue: true,
    );

    await NotificationService.instance.checkAndNotify24HourDeadlines(
      _assignments,
      forceNotify: true,
    );

    if (!mounted) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.notifications_active_rounded, color: AppTheme.warmAmber),
            SizedBox(width: 8),
            Expanded(child: Text('24-Hour Deadline Alerts')),
          ],
        ),
        content: dueSoon.isEmpty
            ? const Text('No incomplete assignments due within 24 hours.')
            : SizedBox(
                width: double.maxFinite,
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: dueSoon.length,
                  separatorBuilder: (_, _) => const Divider(),
                  itemBuilder: (_, i) {
                    final a = dueSoon[i];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        a.title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(formatRelativeDeadline(a.dueDate)),
                    );
                  },
                ),
              ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _logout() async {
    await widget.apiService.logout();
    if (!mounted) return;
    widget.onSignedOut();
  }

  @override
  Widget build(BuildContext context) {
    final urgent24hCount = NotificationService.instance
        .findDueWithin24Hours(_assignments, includeOverdue: false)
        .length;

    return Scaffold(
      appBar: AppBar(
        title: Text(_tabTitles[_currentIndex]),
        actions: [
          IconButton(
            tooltip: '24h Deadline Reminders',
            onPressed: _show24HourRemindersDialog,
            icon: Badge(
              isLabelVisible: urgent24hCount > 0,
              backgroundColor: AppTheme.warmAmber,
              label: Text('$urgent24hCount'),
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loadAllData,
            icon: const Icon(Icons.refresh_rounded),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.account_circle_outlined),
            onSelected: (value) {
              if (value == 'logout') _logout();
            },
            itemBuilder: (_) => [
              PopupMenuItem<String>(
                enabled: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.apiService.currentUser?.name ?? 'User',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppTheme.deepNavy,
                      ),
                    ),
                    Text(
                      widget.apiService.currentUser?.email ?? '',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem<String>(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout_rounded, size: 18),
                    SizedBox(width: 8),
                    Text('Sign Out'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: _buildBody(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard_rounded),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment_rounded),
            label: 'Assignments',
          ),
          NavigationDestination(
            icon: Icon(Icons.schedule_outlined),
            selectedIcon: Icon(Icons.schedule_rounded),
            label: 'Planner',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book_rounded),
            label: 'Subjects',
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppTheme.warmAmber),
      );
    }

    if (_loadError != null && _subjects.isEmpty && _assignments.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 56,
                color: AppTheme.overdueRed,
              ),
              const SizedBox(height: 12),
              Text(
                _loadError!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  color: AppTheme.deepNavy,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _loadAllData,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    return IndexedStack(
      index: _currentIndex,
      children: [
        DashboardScreen(
          userName: widget.apiService.currentUser?.name ?? 'Student',
          subjects: _subjects,
          assignments: _assignments,
          studySessions: _studySessions,
          onRefresh: _loadAllData,
          onStartTimerForAssignment: _openTimerWithAssignment,
          onMarkCompleted: _markAssignmentCompleted,
          onOpenAssignments: () => setState(() => _currentIndex = 1),
        ),
        AssignmentsScreen(
          apiService: widget.apiService,
          assignments: _assignments,
          subjects: _subjects,
          onChanged: _loadAllData,
          onStartTimerForAssignment: _openTimerWithAssignment,
        ),
        PlannerTimerScreen(
          apiService: widget.apiService,
          assignments: _assignments,
          subjects: _subjects,
          studySessions: _studySessions,
          initialAssignment: _timerTargetAssignment,
          onSessionSaved: _loadAllData,
        ),
        SubjectsScreen(
          apiService: widget.apiService,
          subjects: _subjects,
          onChanged: _loadAllData,
        ),
      ],
    );
  }
}
