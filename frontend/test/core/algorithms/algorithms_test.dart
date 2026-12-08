import 'package:flutter_test/flutter_test.dart';

import 'package:studymate/core/algorithms/greedy_scheduler.dart';
import 'package:studymate/core/algorithms/min_heap_priority.dart';
import 'package:studymate/core/algorithms/trie_search.dart';
import 'package:studymate/data/models/assignment.dart';

void main() {
  final baseNow = DateTime(2026, 12, 1, 9, 0);

  Assignment makeTask({
    required int id,
    required String title,
    DateTime? dueDate,
    double hours = 2.0,
    String status = 'pending',
  }) {
    return Assignment(
      id: id,
      userId: 1,
      subjectId: 1,
      title: title,
      dueDate: dueDate,
      estimatedHours: hours,
      status: status,
    );
  }

  test('AssignmentMinHeap surfaces OVERDUE then earliest deadline first', () {
    final heap = AssignmentMinHeap(referenceTime: baseNow);

    final low = makeTask(
      id: 1,
      title: 'Far Future Essay',
      dueDate: baseNow.add(const Duration(days: 10)),
    );
    final high = makeTask(
      id: 2,
      title: 'Tomorrow Quiz',
      dueDate: baseNow.add(const Duration(hours: 20)),
    );
    final overdue = makeTask(
      id: 3,
      title: 'Missed Lab',
      dueDate: baseNow.subtract(const Duration(hours: 2)),
    );

    heap.insert(low);
    heap.insert(high);
    heap.insert(overdue);

    expect(heap.peek()?.id, 3);
    expect(AssignmentMinHeap.computeUrgency(overdue, now: baseNow),
        UrgencyLevel.overdue);
    expect(AssignmentMinHeap.computeUrgency(high, now: baseNow),
        UrgencyLevel.high);
    expect(AssignmentMinHeap.computeUrgency(low, now: baseNow),
        UrgencyLevel.low);
    expect(heap.extractMin()?.id, 3);
    expect(heap.extractMin()?.id, 2);
    expect(heap.extractMin()?.id, 1);
    expect(heap.peek(), isNull);
  });

  test('AssignmentMinHeap breaks equal due_date ties by higher estimated_hours',
      () {
    final heap = AssignmentMinHeap(referenceTime: baseNow);
    final deadline = baseNow.add(const Duration(days: 3));

    final lighter = makeTask(
      id: 10,
      title: 'Short Reading',
      dueDate: deadline,
      hours: 1.5,
    );
    final heavier = makeTask(
      id: 11,
      title: 'Heavy Project',
      dueDate: deadline,
      hours: 5.0,
    );

    heap.insert(lighter);
    heap.insert(heavier);

    expect(AssignmentMinHeap.computeUrgency(lighter, now: baseNow),
        UrgencyLevel.medium);
    expect(heap.peek()?.id, 11);
    expect(heap.extractMin()?.id, 11);
    expect(heap.extractMin()?.id, 10);
  });

  test('AssignmentTrie performs prefix autocomplete and word lookup', () {
    final trie = AssignmentTrie();
    trie.buildIndex([
      makeTask(id: 1, title: 'Binary Search Tree Lab'),
      makeTask(id: 2, title: 'Binary Heap Quiz'),
      makeTask(id: 3, title: 'Linear Algebra Homework'),
    ]);

    final binMatches = trie.searchPrefix('bin');
    expect(binMatches.map((a) => a.id).toSet(), {1, 2});

    final wordMatches = trie.searchPrefix('alg');
    expect(wordMatches.map((a) => a.id).toSet(), {3});

    expect(trie.searchPrefix('xyz'), isEmpty);
    expect(trie.autocompleteSuggestions('bin'),
        ['Binary Heap Quiz', 'Binary Search Tree Lab']);
  });

  test(
      'GreedyStudyPlanner produces non-overlapping intervals and flags at-risk tasks',
      () {
    const planner = GreedyStudyPlanner(
      dailyMaxHours: 3.0,
      dailyStartHour: 9,
      dailyEndHour: 18,
      breakMinutes: 15,
      maxBlockHours: 2.0,
    );

    final tasks = [
      makeTask(
        id: 1,
        title: 'Task A',
        dueDate: DateTime(2026, 12, 2, 18, 0),
        hours: 3.0,
      ),
      makeTask(
        id: 2,
        title: 'Task B',
        dueDate: DateTime(2026, 12, 3, 18, 0),
        hours: 2.0,
      ),
      makeTask(
        id: 3,
        title: 'Impossible Task',
        dueDate: DateTime(2026, 12, 1, 12, 0),
        hours: 6.0,
      ),
    ];

    final result = planner.generateSchedule(tasks, referenceTime: baseNow);
    expect(result.blocks, isNotEmpty);

    for (int i = 1; i < result.blocks.length; i++) {
      final prev = result.blocks[i - 1];
      final curr = result.blocks[i];
      expect(prev.endTime.isAfter(curr.startTime), isFalse);
    }

    for (final block in result.blocks) {
      expect(block.endTime.isAfter(block.assignment.dueDate!), isFalse);
    }

    expect(result.isAtRisk(3), isTrue);
    expect(
      result.atRiskAssignments.any((r) => r.assignment.id == 3 && !r.isOverdue),
      isTrue,
    );
  });
}
