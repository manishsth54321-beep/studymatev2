import '../../data/models/assignment.dart';

/// Priority tiers derived from Earliest Deadline First (EDF) urgency rules.
enum UrgencyLevel {
  overdue,
  high,
  medium,
  low;

  String get label {
    switch (this) {
      case UrgencyLevel.overdue:
        return 'OVERDUE';
      case UrgencyLevel.high:
        return 'HIGH';
      case UrgencyLevel.medium:
        return 'MEDIUM';
      case UrgencyLevel.low:
        return 'LOW';
    }
  }
}

/// Pure Dart Binary Min-Heap combined with Earliest Deadline First (EDF)
/// scheduling priority for [Assignment] tasks.
///
/// No external packages or `dart:collection` PriorityQueue are used.
///
/// Heap ordering invariant:
/// For every node `i` with children `2*i + 1` and `2*i + 2`,
/// `_hasHigherPriority(heap[i], heap[child])` holds true:
///   1. Overdue tasks first (`dueDate != null && dueDate.isBefore(referenceTime)`)
///   2. Earlier `dueDate` (Earliest Deadline First; null due dates come last)
///   3. Larger `estimatedHours` (heavier tasks surface earlier among ties)
///   4. Smaller `id` (deterministic tie-breaker)
///
/// Complexity Summary:
/// - `peek()`       : Time O(1), Space O(1)
/// - `insert()`     : Time O(log N), Space O(1) amortized
/// - `extractMin()` : Time O(log N), Space O(1)
/// - `buildHeap()`  : Time O(N) via bottom-up Floyd heapify, Space O(N)
/// - `toSortedList()`: Time O(N log N), Space O(N)
class AssignmentMinHeap {
  final List<Assignment> _heap = [];
  DateTime _referenceTime;

  AssignmentMinHeap({DateTime? referenceTime})
      : _referenceTime = referenceTime ?? DateTime.now();

  int get length => _heap.length;
  bool get isEmpty => _heap.isEmpty;
  bool get isNotEmpty => _heap.isNotEmpty;

  /// Computes the EDF urgency level for an [Assignment] relative to [now].
  ///
  /// Time Complexity: O(1)
  static UrgencyLevel computeUrgency(
    Assignment assignment, {
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();

    if (assignment.isCompleted) {
      return UrgencyLevel.low;
    }

    final due = assignment.dueDate;
    if (due == null) {
      switch (assignment.priority.toLowerCase()) {
        case 'high':
          return UrgencyLevel.high;
        case 'medium':
          return UrgencyLevel.medium;
        default:
          return UrgencyLevel.low;
      }
    }

    final remaining = due.difference(current);
    if (remaining.isNegative) {
      return UrgencyLevel.overdue;
    }
    if (remaining <= const Duration(hours: 48)) {
      return UrgencyLevel.high;
    }
    if (remaining <= const Duration(days: 5)) {
      return UrgencyLevel.medium;
    }
    return assignment.priority.toLowerCase() == 'high'
        ? UrgencyLevel.high
        : UrgencyLevel.low;
  }

  /// Inserts a single assignment and restores the min-heap property.
  ///
  /// Time Complexity: O(log N) where N is the number of items in the heap.
  /// Space Complexity: O(1) auxiliary.
  void insert(Assignment assignment) {
    _heap.add(assignment);
    _heapifyUp(_heap.length - 1);
  }

  /// Returns the highest-priority (earliest deadline / most urgent) assignment
  /// without removing it from the heap.
  ///
  /// Time Complexity: O(1)
  /// Space Complexity: O(1)
  Assignment? peek() {
    if (_heap.isEmpty) return null;
    return _heap.first;
  }

  /// Removes and returns the highest-priority assignment from the root,
  /// then restores the min-heap invariant.
  ///
  /// Time Complexity: O(log N)
  /// Space Complexity: O(1) auxiliary.
  Assignment? extractMin() {
    if (_heap.isEmpty) return null;
    final minItem = _heap.first;
    final lastItem = _heap.removeLast();
    if (_heap.isNotEmpty) {
      _heap[0] = lastItem;
      _heapifyDown(0);
    }
    return minItem;
  }

  /// Rebuilds the heap in-place from a collection of assignments using Floyd's
  /// bottom-up heap construction algorithm.
  ///
  /// Time Complexity: O(N)
  /// Space Complexity: O(N) to store the heap elements.
  void buildHeap(
    Iterable<Assignment> assignments, {
    bool excludeCompleted = true,
    DateTime? referenceTime,
  }) {
    if (referenceTime != null) {
      _referenceTime = referenceTime;
    }
    _heap.clear();
    for (final item in assignments) {
      if (excludeCompleted && item.isCompleted) continue;
      _heap.add(item);
    }
    for (int i = (_heap.length ~/ 2) - 1; i >= 0; i--) {
      _heapifyDown(i);
    }
  }

  /// Returns all elements in ascending priority order without mutating this heap.
  ///
  /// Time Complexity: O(N log N)
  /// Space Complexity: O(N)
  List<Assignment> toSortedList() {
    final copy = AssignmentMinHeap(referenceTime: _referenceTime);
    copy._heap.addAll(_heap);
    final result = <Assignment>[];
    while (copy.isNotEmpty) {
      final next = copy.extractMin();
      if (next != null) {
        result.add(next);
      }
    }
    return result;
  }

  void clear() => _heap.clear();

  /// Sifts node at [index] upward until the parent has higher or equal priority.
  ///
  /// Time Complexity: O(log N)
  void _heapifyUp(int index) {
    int current = index;
    while (current > 0) {
      final parent = (current - 1) ~/ 2;
      if (_hasHigherPriority(_heap[current], _heap[parent])) {
        _swap(current, parent);
        current = parent;
      } else {
        break;
      }
    }
  }

  /// Sifts node at [index] downward until both children have lower or equal priority.
  ///
  /// Time Complexity: O(log N)
  void _heapifyDown(int index) {
    int current = index;
    final n = _heap.length;

    while (true) {
      final left = 2 * current + 1;
      final right = 2 * current + 2;
      int best = current;

      if (left < n && _hasHigherPriority(_heap[left], _heap[best])) {
        best = left;
      }
      if (right < n && _hasHigherPriority(_heap[right], _heap[best])) {
        best = right;
      }

      if (best == current) {
        break;
      }
      _swap(current, best);
      current = best;
    }
  }

  bool _hasHigherPriority(Assignment a, Assignment b) {
    final dueA = a.dueDate;
    final dueB = b.dueDate;

    final overdueA = dueA != null && dueA.isBefore(_referenceTime);
    final overdueB = dueB != null && dueB.isBefore(_referenceTime);
    if (overdueA != overdueB) {
      return overdueA;
    }

    if (dueA != null && dueB != null) {
      final cmp = dueA.compareTo(dueB);
      if (cmp != 0) return cmp < 0;
    } else if (dueA != null && dueB == null) {
      return true;
    } else if (dueA == null && dueB != null) {
      return false;
    }

    if (a.estimatedHours != b.estimatedHours) {
      return a.estimatedHours > b.estimatedHours;
    }

    return a.id < b.id;
  }

  void _swap(int i, int j) {
    final temp = _heap[i];
    _heap[i] = _heap[j];
    _heap[j] = temp;
  }
}
