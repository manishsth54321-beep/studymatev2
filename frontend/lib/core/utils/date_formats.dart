import 'package:intl/intl.dart';

/// Shared date formats.
class DateFormats {
  DateFormats._();

  /// Format the backend (MySQL DATETIME) expects: 2026-12-08 18:30:00
  static final DateFormat mysqlDateTime = DateFormat('yyyy-MM-dd HH:mm:ss');
}
