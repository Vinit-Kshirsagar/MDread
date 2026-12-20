import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_code_editor/flutter_code_editor.dart';
import 'package:highlight/languages/markdown.dart';

import 'package:mdread/core/document_text_scale.dart';

import 'document_search.dart';

/// A markdown-aware code editor pane with line numbers,
/// syntax highlighting, debounced content-change callbacks,
/// auto-indent on list items, and optional synchronized scrolling.
class EditorPane extends StatefulWidget {
  final String initialContent;
  final ValueChanged<String>? onChanged;

  /// Optional scroll controller for synchronized scrolling.
  final ScrollController? scrollController;

  /// Override theme; if null, reads from [Theme.of(context)].
  final bool? darkMode;

  /// When set, the editor selects this range and scrolls it into view.
  final SearchMatch? searchMatch;

  const EditorPane({
    super.key,
    required this.initialContent,
    this.onChanged,
    this.scrollController,
    this.darkMode,
    this.searchMatch,
  });

  @override
  State<EditorPane> createState() => _EditorPaneState();
}

class _EditorPaneState extends State<EditorPane> {
  late final CodeController _controller;
  late final FocusNode _focusNode;

  // List item prefixes we auto-continue (ordered longest-first for matching).
  static final _listPrefixPatterns = [
    RegExp(r'^(\s*- \[[ xX]\] )'),
    RegExp(r'^(\s*\* )'),
    RegExp(r'^(\s*- )'),
    RegExp(r'^(\s*\d+\. )'),
  ];

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode(onKeyEvent: _handleKeyEvent);
    _controller = CodeController(
      text: widget.initialContent,
      language: markdown,
    );
    _controller.addListener(_onTextChanged);
    final match = widget.searchMatch;
    if (match != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _reveal(match);
      });
    }
  }

  void _onTextChanged() {
    widget.onChanged?.call(_controller.fullText);
  }

  /// Returns the content of the line the cursor is currently on.
  String _currentLine() {
    final text = _controller.text;
    final offset = _controller.selection.baseOffset;
    if (offset < 0 || offset > text.length) return '';
    final start = text.lastIndexOf('\n', offset - 1) + 1;
    final end = text.indexOf('\n', offset);
    return text.substring(start, end == -1 ? text.length : end);
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey != LogicalKeyboardKey.enter) {
      return KeyEventResult.ignored;
    }

    final line = _currentLine();

    for (final pattern in _listPrefixPatterns) {
      final match = pattern.firstMatch(line);
      if (match != null) {
        final prefix = match.group(1)!;
        final contentAfterPrefix = line.substring(prefix.length).trim();

        if (contentAfterPrefix.isEmpty) {
          // Empty list item → remove the prefix (dedent).
          final selection = _controller.selection;
          final text = _controller.text;
          final lineStart =
              text.lastIndexOf('\n', selection.baseOffset - 1) + 1;
          final lineEnd = selection.baseOffset;
          _controller.value = _controller.value.copyWith(
            text: text.replaceRange(lineStart, lineEnd, ''),
            selection: TextSelection.collapsed(offset: lineStart),
          );
        } else {
          // Non-empty list item → continue with the same prefix.
          // For numbered lists increment the number.
          String newPrefix = prefix;
          final numberedMatch = RegExp(r'^(\s*)(\d+)\. $').firstMatch(prefix);
          if (numberedMatch != null) {
            final indent = numberedMatch.group(1)!;
            final num = int.parse(numberedMatch.group(2)!);
            newPrefix = '$indent${num + 1}. ';
          }
          _insertText('\n$newPrefix');
        }
        return KeyEventResult.handled;
      }
    }

    return KeyEventResult.ignored;
  }

  void _insertText(String text) {
    final sel = _controller.selection;
    final current = _controller.text;
    final newText = current.replaceRange(sel.start, sel.end, text);
    _controller.value = _controller.value.copyWith(
      text: newText,
      selection: TextSelection.collapsed(offset: sel.start + text.length),
    );
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(EditorPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialContent != oldWidget.initialContent &&
        widget.initialContent != _controller.text) {
      _controller.text = widget.initialContent;
    }
    if (widget.searchMatch != oldWidget.searchMatch &&
        widget.searchMatch != null) {
      _reveal(widget.searchMatch!);
    }
  }

  void _reveal(SearchMatch match) {
    final text = _controller.text;
    if (match.start < 0 || match.start > text.length) return;
    final end = (match.start + match.length).clamp(0, text.length);
    _controller.selection = TextSelection(
      baseOffset: match.start,
      extentOffset: end,
    );
    final scroll = widget.scrollController;
    if (scroll == null || !scroll.hasClients || text.isEmpty) return;
    final ratio = match.start / text.length;
    final target = ratio * scroll.position.maxScrollExtent;
    scroll.jumpTo(target.clamp(0.0, scroll.position.maxScrollExtent));
  }

  @override
  Widget build(BuildContext context) {
    final isDark =
        widget.darkMode ?? (Theme.of(context).brightness == Brightness.dark);
    final scale = DocumentTextScale.scaleOf(context);

    final theme = isDark ? _githubDarkEditorTheme : _githubLightEditorTheme;
    final bgColor = isDark ? const Color(0xFF0D1117) : const Color(0xFFFFFFFF);
    final gutterColor = isDark
        ? const Color(0xFF161B22)
        : const Color(0xFFF6F8FA);

    return CodeTheme(
      data: CodeThemeData(styles: theme),
      child: SingleChildScrollView(
        controller: widget.scrollController,
        child: CodeField(
          controller: _controller,
          focusNode: _focusNode,
          textStyle: TextStyle(
            fontFamily: 'Courier',
            fontSize: 14 * scale,
            height: 1.6,
            color: isDark ? const Color(0xFFC9D1D9) : const Color(0xFF24292E),
          ),
          gutterStyle: GutterStyle(
            width: 48 * scale,
            textAlign: TextAlign.right,
            background: gutterColor,
            textStyle: TextStyle(
              color: isDark ? const Color(0xFFB1BAC4) : const Color(0xFF6A737D),
              fontSize: 12 * scale,
            ),
          ),
          expands: false,
          wrap: false,
          background: bgColor,
        ),
      ),
    );
  }
}

// GitHub light-inspired token colors for the editor
const _githubLightEditorTheme = {
  'root': TextStyle(
    backgroundColor: Color(0xFFFFFFFF),
    color: Color(0xFF24292E),
  ),
  'keyword': TextStyle(color: Color(0xFFD73A49)),
  'built_in': TextStyle(color: Color(0xFFE36209)),
  'string': TextStyle(color: Color(0xFF032F62)),
  'comment': TextStyle(color: Color(0xFF6A737D), fontStyle: FontStyle.italic),
  'number': TextStyle(color: Color(0xFF005CC5)),
  'title': TextStyle(color: Color(0xFF6F42C1), fontWeight: FontWeight.bold),
  'section': TextStyle(color: Color(0xFF6F42C1), fontWeight: FontWeight.bold),
  'emphasis': TextStyle(fontStyle: FontStyle.italic, color: Color(0xFF24292E)),
  'strong': TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF24292E)),
  'link': TextStyle(
    color: Color(0xFF0366D6),
    decoration: TextDecoration.underline,
  ),
  'quote': TextStyle(color: Color(0xFF6A737D)),
  'code': TextStyle(
    color: Color(0xFF24292E),
    backgroundColor: Color(0xFFF6F8FA),
  ),
  'bullet': TextStyle(color: Color(0xFFD73A49)),
};

// GitHub dark-inspired token colors for the editor
const _githubDarkEditorTheme = {
  'root': TextStyle(
    backgroundColor: Color(0xFF0D1117),
    color: Color(0xFFC9D1D9),
  ),
  'keyword': TextStyle(color: Color(0xFFFF7B72)),
  'built_in': TextStyle(color: Color(0xFFFFA657)),
  'string': TextStyle(color: Color(0xFFA5D6FF)),
  'comment': TextStyle(color: Color(0xFF8B949E), fontStyle: FontStyle.italic),
  'number': TextStyle(color: Color(0xFF79C0FF)),
  'title': TextStyle(color: Color(0xFFD2A8FF), fontWeight: FontWeight.bold),
  'section': TextStyle(color: Color(0xFFD2A8FF), fontWeight: FontWeight.bold),
  'emphasis': TextStyle(fontStyle: FontStyle.italic, color: Color(0xFFC9D1D9)),
  'strong': TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFC9D1D9)),
  'link': TextStyle(
    color: Color(0xFF58A6FF),
    decoration: TextDecoration.underline,
  ),
  'quote': TextStyle(color: Color(0xFFB1BAC4)),
  'code': TextStyle(
    color: Color(0xFFC9D1D9),
    backgroundColor: Color(0xFF161B22),
  ),
  'bullet': TextStyle(color: Color(0xFFFF7B72)),
};
