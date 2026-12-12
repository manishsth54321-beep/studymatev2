import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/ui_helpers.dart';
import '../../data/models/subject.dart';
import '../../core/network/api_exception.dart';
import '../../data/api_service.dart';

/// Subjects CRUD screen.
class SubjectsScreen extends StatefulWidget {
  final ApiService apiService;
  final List<SubjectModel> subjects;
  final Future<void> Function() onChanged;

  const SubjectsScreen({
    super.key,
    required this.apiService,
    required this.subjects,
    required this.onChanged,
  });

  @override
  State<SubjectsScreen> createState() => _SubjectsScreenState();
}

class _SubjectsScreenState extends State<SubjectsScreen> {
  static const List<String> _paletteHex = [
    '#1E293B',
    '#D97706',
    '#4F46E5',
    '#059669',
    '#DC2626',
    '#2563EB',
    '#7C3AED',
    '#0D9488',
  ];

  Future<void> _openSubjectModal({SubjectModel? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final codeCtrl = TextEditingController(text: existing?.code ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    String selectedColor = existing?.color ?? _paletteHex[2];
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
                            existing == null ? 'Add Subject' : 'Edit Subject',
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
                      TextFormField(
                        controller: nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Subject Name *',
                          hintText: 'e.g. Data Structures & Algorithms',
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Subject name is required';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: codeCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Course Code (optional)',
                          hintText: 'e.g. CS-204',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: descCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Description (optional)',
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Color Tag',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppTheme.deepNavy,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: _paletteHex.map((hex) {
                          final color = parseHexColor(hex);
                          final selected =
                              selectedColor.toUpperCase() == hex.toUpperCase();
                          return GestureDetector(
                            onTap: () =>
                                setModalState(() => selectedColor = hex),
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                                border: selected
                                    ? Border.all(
                                        color: AppTheme.warmAmber,
                                        width: 3,
                                      )
                                    : null,
                              ),
                              child: selected
                                  ? const Icon(
                                      Icons.check_rounded,
                                      color: Colors.white,
                                      size: 18,
                                    )
                                  : null,
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 22),
                      FilledButton(
                        onPressed: saving
                            ? null
                            : () async {
                                if (!formKey.currentState!.validate()) return;
                                setModalState(() {
                                  saving = true;
                                  errorMsg = null;
                                });
                                try {
                                  if (existing == null) {
                                    await widget.apiService.subjects.create(
                                      name: nameCtrl.text,
                                      code: codeCtrl.text,
                                      color: selectedColor,
                                      description: descCtrl.text,
                                    );
                                  } else {
                                    await widget.apiService.subjects.update(
                                      id: existing.id,
                                      name: nameCtrl.text,
                                      code: codeCtrl.text,
                                      color: selectedColor,
                                      description: descCtrl.text,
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
                                    ? 'Create Subject'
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
      nameCtrl.dispose();
      codeCtrl.dispose();
      descCtrl.dispose();
    });
  }

  Future<void> _confirmDelete(SubjectModel subject) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Subject?'),
        content: Text(
          'Deleting "${subject.name}" will also remove its assignments. Continue?',
        ),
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

    if (confirmed != true) return;

    try {
      await widget.apiService.subjects.delete(subject.id);
      await widget.onChanged();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Deleted "${subject.name}"')),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openSubjectModal(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Subject'),
      ),
      body: RefreshIndicator(
        color: AppTheme.warmAmber,
        onRefresh: widget.onChanged,
        child: widget.subjects.isEmpty
            ? ListView(
                padding: const EdgeInsets.all(24),
                children: const [
                  SizedBox(height: 80),
                  Icon(
                    Icons.menu_book_rounded,
                    size: 64,
                    color: AppTheme.textMuted,
                  ),
                  SizedBox(height: 16),
                  Text(
                    'No subjects yet',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.deepNavy,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Tap "Add Subject" to organize your courses before creating assignments.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.textMuted),
                  ),
                ],
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                itemCount: widget.subjects.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (ctx, index) {
                  final subject = widget.subjects[index];
                  final color = parseHexColor(subject.color);

                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.book_rounded,
                              color: color,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        subject.name,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.deepNavy,
                                        ),
                                      ),
                                    ),
                                    if (subject.code != null &&
                                        subject.code!.isNotEmpty)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppTheme.backgroundLight,
                                          borderRadius:
                                              BorderRadius.circular(6),
                                          border: Border.all(
                                            color: AppTheme.borderLight,
                                          ),
                                        ),
                                        child: Text(
                                          subject.code!,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.deepNavy,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                if (subject.description != null &&
                                    subject.description!.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    subject.description!,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: AppTheme.textMuted,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 14,
                                  children: [
                                    Text(
                                      '${subject.assignmentCount} tasks',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.textMuted,
                                      ),
                                    ),
                                    Text(
                                      '${formatStudyMinutes(subject.totalStudyMinutes)} studied',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.warmAmber,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          PopupMenuButton<String>(
                            onSelected: (action) {
                              if (action == 'edit') {
                                _openSubjectModal(existing: subject);
                              } else if (action == 'delete') {
                                _confirmDelete(subject);
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'edit',
                                child: Text('Edit'),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text(
                                  'Delete',
                                  style: TextStyle(color: AppTheme.overdueRed),
                                ),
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
    );
  }
}
