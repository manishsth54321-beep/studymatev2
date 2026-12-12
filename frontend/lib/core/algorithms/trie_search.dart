import '../../data/models/assignment.dart';

/// Node in the Prefix Tree (Trie) storing character transitions and
/// matching assignment IDs for rapid subtree collection.
class TrieNode {
  final Map<String, TrieNode> children = {};
  bool isEndOfWord = false;
  final Set<int> assignmentIds = {};
}

/// Pure Dart Trie (Prefix Tree) for instant O(L) assignment title autocomplete
/// and prefix search.
///
/// Both the full normalized title and individual whitespace-separated tokens
/// are indexed so users can search by full title prefix ("Data Struct") or
/// word prefix ("Structures") with deterministic O(L) prefix traversal.
///
/// Complexity Summary (where L = query prefix length, T = title length,
/// N = total assignments, K = matched results in subtree):
/// - `insert(assignment)`        : Time O(T), Space O(T)
/// - `buildIndex(assignments)`   : Time O(N * T_avg), Space O(N * T_avg)
/// - `searchPrefix(prefix)`      : Time O(L + K) — O(L) Trie descent + O(K) result collection
/// - `autocompleteTitles(prefix)`: Time O(L + K)
class AssignmentTrie {
  final TrieNode _root = TrieNode();
  final Map<int, Assignment> _assignmentsById = {};

  int get size => _assignmentsById.length;

  /// Clears all indexed assignments and resets the root node.
  ///
  /// Time Complexity: O(1)
  void clear() {
    _root.children.clear();
    _root.isEndOfWord = false;
    _root.assignmentIds.clear();
    _assignmentsById.clear();
  }

  /// Rebuilds the entire Trie from [assignments].
  ///
  /// Time Complexity: O(N * T_avg)
  /// Space Complexity: O(N * T_avg)
  void buildIndex(Iterable<Assignment> assignments) {
    clear();
    for (final assignment in assignments) {
      insert(assignment);
    }
  }

  /// Inserts an [Assignment] into the Trie under its normalized title and words.
  ///
  /// Time Complexity: O(T) where T is the length of `assignment.title`.
  /// Space Complexity: O(T)
  void insert(Assignment assignment) {
    _assignmentsById[assignment.id] = assignment;
    final normalized = assignment.title.trim().toLowerCase();
    if (normalized.isEmpty) return;

    // Index full title for exact-prefix autocomplete.
    _insertKey(normalized, assignment.id);

    // Also index individual words so multi-word titles match on any word prefix.
    final tokens = normalized.split(RegExp(r'\s+'));
    for (final token in tokens) {
      if (token.isNotEmpty && token != normalized) {
        _insertKey(token, assignment.id);
      }
    }
  }

  void _insertKey(String key, int assignmentId) {
    TrieNode current = _root;
    for (int i = 0; i < key.length; i++) {
      final char = key[i];
      current = current.children.putIfAbsent(char, () => TrieNode());
    }
    current.isEndOfWord = true;
    current.assignmentIds.add(assignmentId);
  }

  /// Traverses down L characters for [prefix] in O(L) time, then collects
  /// unique matching [Assignment] objects from the prefix subtree.
  ///
  /// Time Complexity: O(L + K), where L is `prefix.length` and K is the number
  /// of nodes/matches in the matched subtree.
  List<Assignment> searchPrefix(String prefix) {
    final normalized = prefix.trim().toLowerCase();
    if (normalized.isEmpty) {
      return _assignmentsById.values.toList();
    }

    TrieNode? current = _root;
    for (int i = 0; i < normalized.length; i++) {
      final char = normalized[i];
      current = current?.children[char];
      if (current == null) {
        return const [];
      }
    }

    final matchedIds = <int>{};
    _collectIds(current!, matchedIds);

    final results = <Assignment>[];
    for (final id in matchedIds) {
      final item = _assignmentsById[id];
      if (item != null) {
        results.add(item);
      }
    }
    return results;
  }

  /// Returns up to [limit] distinct assignment titles matching [prefix] in O(L + K).
  List<String> autocompleteSuggestions(String prefix, {int limit = 6}) {
    final normalized = prefix.trim().toLowerCase();
    if (normalized.isEmpty) return const [];

    final matches = searchPrefix(normalized);
    final seen = <String>{};
    final suggestions = <String>[];

    // Prefer titles starting directly with the typed prefix first.
    matches.sort((a, b) {
      final aStarts = a.title.toLowerCase().startsWith(normalized) ? 0 : 1;
      final bStarts = b.title.toLowerCase().startsWith(normalized) ? 0 : 1;
      if (aStarts != bStarts) return aStarts.compareTo(bStarts);
      return a.title.compareTo(b.title);
    });

    for (final item in matches) {
      if (seen.add(item.title)) {
        suggestions.add(item.title);
        if (suggestions.length >= limit) break;
      }
    }
    return suggestions;
  }

  void _collectIds(TrieNode node, Set<int> outIds) {
    if (node.isEndOfWord && node.assignmentIds.isNotEmpty) {
      outIds.addAll(node.assignmentIds);
    }
    for (final child in node.children.values) {
      _collectIds(child, outIds);
    }
  }
}
