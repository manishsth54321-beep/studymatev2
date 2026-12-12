import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/algorithms/min_heap_priority.dart';
import '../../core/algorithms/trie_search.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/assignment.dart';
import '../../data/models/subject.dart';
import '../../core/network/api_exception.dart';
import '../../data/api_service.dart';

/// Assignments management screen featuring:
/// - [AssignmentTrie] O(L) prefix autocomplete search bar
/// - Status & urgency filter chips
/// - [AssignmentMinHeap] EDF priority sorting and badges
/// - Add / Edit modal with due date picker & estimated_hours
class AssignmentsScreen extends StatefulWidget {
  final ApiService apiService;
  final List<Assignment> assignments;
  final List<SubjectModel> subjects;
  final Future<void> Function() onChanged;
  final void Function(Assignment assignment) onStartTimerForAssignment;

  const AssignmentsScreen({
    super.key,
    required this.apiService,
    required this.assignments,
    required this.subjects,
    required this.onChanged,
    required this.onStartTimerForAssignment,
  });

  @override
  State<AssignmentsScreen> createState() => _AssignmentsScreenState();
}

class _AssignmentsScreenState extends State<AssignmentsScreen> {
  final TextEditingController _searchController = TextEditingController();
  final AssignmentTrie _trie = AssignmentTrie();

  String _searchQuery = '';
  String _statusFilter = 'all'; // 'all', 'pending', 'in_progress', 'completed'
  UrgencyLevel? _urgencyFilter;

  @override
  void initState() {
    super.initState();
    _trie.buildIndex(widget.assignments);
  }

  @override
  void didUpdateWidget(covariant AssignmentsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.assignments, widget.assignments)) {
      _trie.buildIndex(widget.assignments);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Assignment> _filteredAndSortedAssignments(DateTime now) {
    // O(L) Trie lookup when search text is present.
    final baseList = _searchQuery.trim().isEmpty
        ? widget.assignments
        : _trie.searchPrefix(_searchQuery);

    final filtered = baseList.where((a) {
      if (_statusFilter != 'all' && a.status != _statusFilter) {
        return false;
      }
      if (_urgencyFilter != null) {
        final level = AssignmentMinHeap.computeUrgency(a, now: now);
        if (level != _urgencyFilter) return false;
      }
      return true;
    }).toList();

    // Sort active items via AssignmentMinHeap, keeping completed items at bottom.
    final activeHeap = AssignmentMinHeap(referenceTime: now);
    activeHeap.buildHeap(filtered, excludeCompleted: true, referenceTime: now);
    final orderedActive = activeHeap.toSortedList();
    final completed = filtered.where((a) => a.isCompleted).toList();

    return [...orderedActive, ...completed];
  }

  Future<void> _openAssignmentModal({Assignment? existing}) async {
    if (widget.subjects.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please create at least one Subject first.'),
        ),
      );
      return;
    }

    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final hoursCtrl = TextEditingController(
      text: (existing?.estimatedHours ?? 2.0).toStringAsFixed(1),
    );

    int selectedSubjectId = existing?.subjectId ?? widget.subjects.first.id;
    if (!widget.subjects.any((s) => s.id == selectedSubjectId)) {
      selectedSubjectId = widget.subjects.first.id;
    }

    DateTime? selectedDueDate =
        existing?.dueDate ?? DateTime.now().add(const Duration(days: 2));
    String selectedPriority = existing?.priority ?? 'medium';
    String selectedStatus = existing?.status ?? 'pending';

    final formKey = GlobalKey<FormState>();
    bool saving = false;
    String? errorMsg;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            Future<void> pickDueDateTime() async {
              final now = DateTime.now();
              final initial = selectedDueDate ?? now.add(const Duration(days: 1));
              final pickedDate = await showDatePicker(
                context: ctx,
                initialDate: initial,
                firstDate: now.subtract(const Duration(days: 30)),
                lastDate: now.add(const Duration(days: 365 * 2)),
              );
              if (pickedDate == null || !ctx.mounted) return;

              final pickedTime = await showTimePicker(
                context: ctx,
                initialTime: TimeOfDay.fromDateTime(initial),
              );
              if (!ctx.mounted) return;

              final time = pickedTime ?? const TimeOfDay(hour: 23, minute: 59);
              setModalState(() {
                selectedDueDate = DateTime(
                  pickedDate.year,
                  pickedDate.month,
                  pickedDate.day,
                  time.hour,
                  time.minute,
                );
              });
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Text(
                            existing == null
                                ? 'New Assignment'
                                : 'Edit Assignment',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.deepNavy,
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            onPressed: () => Navigator.of(sheetCtx).pop(),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (errorMsg != null) ...[
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEE2E2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            errorMsg!,
                            style: const TextStyle(
                              color: AppTheme.overdueRed,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      DropdownButtonFormField<int>(
                        initialValue: selectedSubjectId,
                        decoration: const InputDecoration(
                          labelText: 'Subject *',
                        ),
                        items: widget.subjects
                            .map(
                              (s) => DropdownMenuItem<int>(
                                value: s.id,
                                child: Text(
                                  s.code != null && s.code!.isNotEmpty
                                      ? '${s.code} • ${s.name}'
                                      : s.name,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setModalState(() => selectedSubjectId = val);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: titleCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Assignment Title *',
                          hintText: 'e.g. Lab 4: Binary Heap Implementation',
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Title is required';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: descCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Description / Notes (optional)',
                        ),
                      ),
                      const SizedBox(height: 12),
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: pickDueDateTime,
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: 'Due Date & Time',
                            prefixIcon: const Icon(Icons.event_rounded),
                            suffixIcon: selectedDueDate != null
                                ? IconButton(
                                    icon: const Icon(Icons.clear_rounded),
                                    onPressed: () => setModalState(
                                      () => selectedDueDate = null,
                                    ),
                                  )
                                : null,
                          ),
                          child: Text(
                            selectedDueDate == null
                                ? 'No due date (tap to pick)'
                                : DateFormat('EEE, MMM d yyyy • h:mm a')
                                    .format(selectedDueDate!),
                            style: TextStyle(
                              color: selectedDueDate == null
                                  ? AppTheme.textMuted
                                  : AppTheme.deepNavy,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: hoursCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Estimated Hours *',
                          prefixIcon: Icon(Icons.hourglass_top_rounded),
                          suffixText: 'hrs',
                        ),
                        validator: (v) {
                          final parsed = double.tryParse((v ?? '').trim());
                          if (parsed == null || parsed <= 0 || parsed > 999) {
                            return 'Enter hours between 0.25 and 999';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [0.5, 1.0, 2.0, 3.0, 5.0].map((h) {
                          return ActionChip(
                            label: Text('${h}h'),
                            onPressed: () {
                              hoursCtrl.text = h.toString();
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: selectedPriority,
                              decoration: const InputDecoration(
                                labelText: 'Base Priority',
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'low',
                                  child: Text('Low'),
                                ),
                                DropdownMenuItem(
                                  value: 'medium',
                                  child: Text('Medium'),
                                ),
                                DropdownMenuItem(
                                  value: 'high',
                                  child: Text('High'),
                                ),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  setModalState(() => selectedPriority = v);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: selectedStatus,
                              decoration: const InputDecoration(
                                labelText: 'Status',
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'pending',
                                  child: Text('Pending'),
                                ),
                                DropdownMenuItem(
                                  value: 'in_progress',
                                  child: Text('In Progress'),
                                ),
                                DropdownMenuItem(
                                  value: 'completed',
                                  child: Text('Completed'),
                                ),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  setModalState(() => selectedStatus = v);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: saving
                            ? null
                            : () async {
                                if (!formKey.currentState!.validate()) return;
                                final hours =
                                    double.parse(hoursCtrl.text.trim());
                                setModalState(() {
                                  saving = true;
                                  errorMsg = null;
                                });
                                try {
                                  if (existing == null) {
                                    await widget.apiService.assignments.create(
                                      subjectId: selectedSubjectId,
                                      title: titleCtrl.text,
                                      description: descCtrl.text,
                                      dueDate: selectedDueDate,
                                      estimatedHours: hours,
                                      status: selectedStatus,
                                      priority: selectedPriority,
                                    );
                                  } else {
                                    await widget.apiService.assignments.update(
                                      id: existing.id,
                                      subjectId: selectedSubjectId,
                                      title: titleCtrl.text,
                                      description: descCtrl.text,
                                      dueDate: selectedDueDate,
                                      updateDueDate: true,
                                      estimatedHours: hours,
                                      status: selectedStatus,
                                      priority: selectedPriority,
                                    );
                                  }
                                  if (!sheetCtx.mounted) return;
                                  Navigator.of(sheetCtx).pop();
                                  await widget.onChanged();
                                } on ApiException catch (e) {
                                  setModalState(() {
                                    saving = false;
                                    errorMsg = e.message;
                                  });
                                }
                              },
                        child: saving
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                existing == null
                                    ? 'Create Assignment'
                                    : 'Save Changes',
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    // showModalBottomSheet/showDialog return as soon as the route is popped, while it is
    // still animating out. Dispose after the animation so the TextFields never use a
    // disposed controller (that caused the red "_dependents.isEmpty" screen).
    Future<void>.delayed(const Duration(milliseconds: 600), () {
      titleCtrl.dispose();
      descCtrl.dispose();
      hoursCtrl.dispose();
    });
  }

  Future<void> _toggleCompleted(Assignment item) async {
    final nextStatus = item.isCompleted ? 'pending' : 'completed';
    try {
      await widget.apiService.assignments.update(
        id: item.id,
        status: nextStatus,
      );
      await widget.onChanged();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  Future<void> _confirmDelete(Assignment item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Assignment?'),
        content: Text('Delete "${item.title}" permanently?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.overdueRed,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (ok != true) return;
    try {
      await widget.apiService.assignments.delete(item.id);
      await widget.onChanged();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final items = _filteredAndSortedAssignments(now);
    final suggestions = _searchQuery.trim().isEmpty
        ? const <String>[]
        : _trie.autocompleteSuggestions(_searchQuery, limit: 5);

    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAssignmentModal(),
        icon: const Icon(Icons.add_task_rounded),
        label: const Text('Add Task'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _searchQuery = value),
                  decoration: InputDecoration(
                    hintText: 'Instant Trie search by assignment title...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                  ),
                ),
                if (suggestions.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: suggestions.map((title) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ActionChip(
                            avatar: const Icon(
                              Icons.subdirectory_arrow_right_rounded,
                              size: 16,
                              color: AppTheme.warmAmber,
                            ),
                            label: Text(title),
                            onPressed: () {
                              _searchController.text = title;
                              _searchController.selection =
                                  TextSelection.collapsed(offset: title.length);
                              setState(() => _searchQuery = title);
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildStatusChip('all', 'All'),
                      const SizedBox(width: 6),
                      _buildStatusChip('pending', 'Pending'),
                      const SizedBox(width: 6),
                      _buildStatusChip('in_progress', 'In Progress'),
                      const SizedBox(width: 6),
                      _buildStatusChip('completed', 'Completed'),
                      const SizedBox(width: 10),
                      Container(
                        width: 1,
                        height: 24,
                        color: AppTheme.borderLight,
                      ),
                      const SizedBox(width: 10),
                      ...UrgencyLevel.values.map((lvl) {
                        final selected = _urgencyFilter == lvl;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: FilterChip(
                            label: Text(lvl.label),
                            selected: selected,
                            selectedColor: urgencySurfaceColor(lvl),
                            labelStyle: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: selected
                                  ? urgencyColor(lvl)
                                  : AppTheme.deepNavy,
                            ),
                            onSelected: (isSel) {
                              setState(() {
                                _urgencyFilter = isSel ? lvl : null;
                              });
                            },
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppTheme.warmAmber,
              onRefresh: widget.onChanged,
              child: items.isEmpty
                  ? ListView(
                      padding: const EdgeInsets.all(24),
                      children: const [
                        SizedBox(height: 70),
                        Icon(
                          Icons.assignment_turned_in_outlined,
                          size: 60,
                          color: AppTheme.textMuted,
                        ),
                        SizedBox(height: 14),
                        Text(
                          'No matching assignments',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.deepNavy,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Try clearing filters or tap "Add Task" to create a new assignment.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppTheme.textMuted),
                        ),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 92),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (ctx, index) {
                        final item = items[index];
                        final urgency =
                            AssignmentMinHeap.computeUrgency(item, now: now);
                        final subjectColor = parseHexColor(item.subjectColor);

                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Checkbox(
                                      value: item.isCompleted,
                                      activeColor: AppTheme.warmAmber,
                                      onChanged: (_) => _toggleCompleted(item),
                                    ),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  item.title,
                                                  style: TextStyle(
                                                    fontSize: 16,
                                                    fontWeight: FontWeight.w700,
                                                    color: item.isCompleted
                                                        ? AppTheme.textMuted
                                                        : AppTheme.deepNavy,
                                                    decoration: item.isCompleted
                                                        ? TextDecoration
                                                            .lineThrough
                                                        : null,
                                                  ),
                                                ),
                                              ),
                                              if (!item.isCompleted)
                                                UrgencyBadge(level: urgency)
                                              else
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 10,
                                                    vertical: 4,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        const Color(0xFFD1FAE5),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            999),
                                                  ),
                                                  child: const Text(
                                                    'DONE',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color:
                                                          AppTheme.lowEmerald,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                          if (item.description != null &&
                                              item.description!.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              item.description!,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 13,
                                                color: AppTheme.textMuted,
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 8),
                                          Wrap(
                                            spacing: 10,
                                            runSpacing: 6,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            children: [
                                              if (item.subjectName != null)
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 8,
                                                    vertical: 3,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: subjectColor
                                                        .withValues(alpha: 0.12),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            6),
                                                  ),
                                                  child: Text(
                                                    item.subjectName!,
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: subjectColor,
                                                    ),
                                                  ),
                                                ),
                                              Text(
                                                formatRelativeDeadline(
                                                  item.dueDate,
                                                  now: now,
                                                ),
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: (!item.isCompleted &&
                                                          urgency ==
                                                              UrgencyLevel
                                                                  .overdue)
                                                      ? AppTheme.overdueRed
                                                      : AppTheme.textMuted,
                                                ),
                                              ),
                                              Text(
                                                '${item.estimatedHours.toStringAsFixed(1)}h',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppTheme.deepNavy,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const Divider(height: 16),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    if (!item.isCompleted)
                                      TextButton.icon(
                                        onPressed: () => widget
                                            .onStartTimerForAssignment(item),
                                        icon: const Icon(
                                          Icons.timer_outlined,
                                          size: 18,
                                        ),
                                        label: const Text('Study'),
                                      ),
                                    TextButton.icon(
                                      onPressed: () =>
                                          _openAssignmentModal(existing: item),
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 18,
                                      ),
                                      label: const Text('Edit'),
                                    ),
                                    TextButton.icon(
                                      onPressed: () => _confirmDelete(item),
                                      style: TextButton.styleFrom(
                                        foregroundColor: AppTheme.overdueRed,
                                      ),
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 18,
                                      ),
                                      label: const Text('Delete'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip(String value, String label) {
    final selected = _statusFilter == value;
    return FilterChip(
      label: Text(label),
      selected: selected,
      selectedColor: AppTheme.deepNavy,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: selected ? Colors.white : AppTheme.deepNavy,
      ),
      checkmarkColor: Colors.white,
      onSelected: (_) => setState(() => _statusFilter = value),
    );
  }
}
