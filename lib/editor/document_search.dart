import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Asks [EditorSplitView] to open find or move to another match.
enum SearchCommand { open, next, previous }

class DocumentSearchController extends ChangeNotifier {
  SearchCommand? _pending;

  void open() => _dispatch(SearchCommand.open);

  void findNext() => _dispatch(SearchCommand.next);

  void findPrevious() => _dispatch(SearchCommand.previous);

  void _dispatch(SearchCommand command) {
    _pending = command;
    notifyListeners();
  }

  SearchCommand? take() {
    final command = _pending;
    _pending = null;
    return command;
  }
}

class SearchMatch {
  final int start;
  final int length;

  const SearchMatch({required this.start, required this.length});

  @override
  bool operator ==(Object other) =>
      other is SearchMatch && other.start == start && other.length == length;

  @override
  int get hashCode => Object.hash(start, length);
}

List<SearchMatch> findMatches(
  String text,
  String query, {
  required bool caseSensitive,
}) {
  if (query.isEmpty) return const [];
  final haystack = caseSensitive ? text : text.toLowerCase();
  final needle = caseSensitive ? query : query.toLowerCase();
  if (needle.isEmpty) return const [];

  final matches = <SearchMatch>[];
  var from = 0;
  while (from <= haystack.length - needle.length) {
    final index = haystack.indexOf(needle, from);
    if (index < 0) break;
    matches.add(SearchMatch(start: index, length: query.length));
    from = index + needle.length;
  }
  return matches;
}

class DocumentFindBar extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final int matchCount;
  final int activeIndex;
  final bool caseSensitive;
  final ValueChanged<String> onChanged;
  final VoidCallback onNext;
  final VoidCallback onPrevious;
  final VoidCallback onToggleCase;
  final VoidCallback onClose;

  const DocumentFindBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.matchCount,
    required this.activeIndex,
    required this.caseSensitive,
    required this.onChanged,
    required this.onNext,
    required this.onPrevious,
    required this.onToggleCase,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final background = isDark
        ? const Color(0xFF2C2C2E)
        : const Color(0xFFF2F2F7);
    final foreground = isDark
        ? const Color(0xFFF2F2F7)
        : const Color(0xFF1C1C1E);
    final muted = isDark ? const Color(0xFFD1D1D6) : const Color(0xFF636366);
    final fieldFill = isDark
        ? const Color(0xFF1C1C1E)
        : const Color(0xFFFFFFFF);
    final status = controller.text.isEmpty
        ? ''
        : matchCount == 0
        ? 'No matches'
        : '${activeIndex + 1} of $matchCount';

    return Material(
      color: background,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          children: [
            Icon(Icons.search, size: 16, color: muted),
            const SizedBox(width: 6),
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                style: TextStyle(
                  fontSize: 13,
                  color: foreground,
                  decoration: TextDecoration.none,
                ),
                cursorColor: foreground,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Find',
                  hintStyle: TextStyle(fontSize: 13, color: muted),
                  filled: true,
                  fillColor: fieldFill,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: onChanged,
                onSubmitted: (_) => onNext(),
                textInputAction: TextInputAction.search,
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 72,
              child: Text(
                status,
                style: TextStyle(fontSize: 12, color: muted),
                textAlign: TextAlign.end,
              ),
            ),
            IconButton(
              tooltip: 'Previous match',
              icon: Icon(Icons.keyboard_arrow_up, color: foreground),
              visualDensity: VisualDensity.compact,
              onPressed: matchCount == 0 ? null : onPrevious,
            ),
            IconButton(
              tooltip: 'Next match',
              icon: Icon(Icons.keyboard_arrow_down, color: foreground),
              visualDensity: VisualDensity.compact,
              onPressed: matchCount == 0 ? null : onNext,
            ),
            IconButton(
              tooltip: caseSensitive ? 'Match case: on' : 'Match case: off',
              icon: Icon(
                Icons.text_fields,
                size: 18,
                color: caseSensitive ? foreground : muted,
              ),
              visualDensity: VisualDensity.compact,
              onPressed: onToggleCase,
            ),
            IconButton(
              tooltip: 'Close',
              icon: Icon(Icons.close, size: 18, color: foreground),
              visualDensity: VisualDensity.compact,
              onPressed: onClose,
            ),
          ],
        ),
      ),
    );
  }
}

class OpenSearchIntent extends Intent {
  const OpenSearchIntent();
}

class FindNextIntent extends Intent {
  const FindNextIntent();
}

class FindPreviousIntent extends Intent {
  const FindPreviousIntent();
}

Map<ShortcutActivator, Intent> get documentSearchShortcuts => {
  const SingleActivator(LogicalKeyboardKey.keyF, meta: true):
      const OpenSearchIntent(),
  const SingleActivator(LogicalKeyboardKey.keyF, control: true):
      const OpenSearchIntent(),
  const SingleActivator(LogicalKeyboardKey.keyG, meta: true):
      const FindNextIntent(),
  const SingleActivator(LogicalKeyboardKey.keyG, control: true):
      const FindNextIntent(),
  const SingleActivator(LogicalKeyboardKey.keyG, meta: true, shift: true):
      const FindPreviousIntent(),
  const SingleActivator(LogicalKeyboardKey.keyG, control: true, shift: true):
      const FindPreviousIntent(),
};
