import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../algorithms/min_heap_priority.dart';
import '../theme/app_theme.dart';

/// Parses a `#RRGGBB` or `#AARRGGBB` hex color string into a Flutter [Color].
Color parseHexColor(
  String? hex, {
  Color fallback = AppTheme.deepNavy,
}) {
  if (hex == null || hex.trim().isEmpty) return fallback;
  var cleaned = hex.trim().replaceFirst('#', '');
  if (cleaned.length == 6) {
    cleaned = 'FF$cleaned';
  }
  final parsed = int.tryParse(cleaned, radix: 16);
  if (parsed == null) return fallback;
  return Color(parsed);
}

Color urgencyColor(UrgencyLevel level) {
  switch (level) {
    case UrgencyLevel.overdue:
      return AppTheme.overdueRed;
    case UrgencyLevel.high:
      return AppTheme.highAmber;
    case UrgencyLevel.medium:
      return AppTheme.mediumBlue;
    case UrgencyLevel.low:
      return AppTheme.lowEmerald;
  }
}

Color urgencySurfaceColor(UrgencyLevel level) {
  switch (level) {
    case UrgencyLevel.overdue:
      return const Color(0xFFFEE2E2);
    case UrgencyLevel.high:
      return const Color(0xFFFEF3C7);
    case UrgencyLevel.medium:
      return const Color(0xFFDBEAFE);
    case UrgencyLevel.low:
      return const Color(0xFFD1FAE5);
  }
}

String formatRelativeDeadline(DateTime? dueDate, {DateTime? now}) {
  if (dueDate == null) return 'No due date';
  final current = now ?? DateTime.now();
  final diff = dueDate.difference(current);

  if (diff.isNegative) {
    final abs = diff.abs();
    if (abs.inDays >= 1) {
      return 'Overdue by ${abs.inDays}d ${abs.inHours % 24}h';
    }
    if (abs.inHours >= 1) {
      return 'Overdue by ${abs.inHours}h ${abs.inMinutes % 60}m';
    }
    return 'Overdue by ${abs.inMinutes.clamp(1, 59)}m';
  }

  if (diff.inDays >= 1) {
    return 'Due in ${diff.inDays}d ${diff.inHours % 24}h';
  }
  if (diff.inHours >= 1) {
    return 'Due in ${diff.inHours}h ${diff.inMinutes % 60}m';
  }
  return 'Due in ${diff.inMinutes.clamp(1, 59)}m';
}

String formatDateTimeShort(DateTime? dt) {
  if (dt == null) return 'No deadline';
  return DateFormat('MMM d, yyyy • h:mm a').format(dt);
}

String formatStudyMinutes(int totalMinutes) {
  if (totalMinutes < 60) {
    return '${totalMinutes}m';
  }
  final hours = totalMinutes ~/ 60;
  final mins = totalMinutes % 60;
  if (mins == 0) return '${hours}h';
  return '${hours}h ${mins}m';
}

/// Compact pill badge rendering [UrgencyLevel] (`OVERDUE`, `HIGH`, `MEDIUM`, `LOW`).
class UrgencyBadge extends StatelessWidget {
  final UrgencyLevel level;

  const UrgencyBadge({super.key, required this.level});

  @override
  Widget build(BuildContext context) {
    final fg = urgencyColor(level);
    final bg = urgencySurfaceColor(level);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.3)),
      ),
      child: Text(
        level.label,
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
