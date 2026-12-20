import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../editor/document_search.dart';
import '../editor/editor_pane.dart';
import '../preview/markdown_preview.dart';

/// Which panes are visible.
enum ViewMode { previewOnly, split, editorOnly }

/// The primary view.
/// - Wide (≥700px): side-by-side split with a draggable divider.
/// - Narrow (<700px): tab switcher (Edit / Preview).
/// Default view is [ViewMode.previewOnly].
class EditorSplitView extends StatefulWidget {
  final String initialContent;
  final void Function(String)? onChanged;

  /// When set, the parent owns the visible panes. Used by the macOS menus
  /// and toolbar. When null, the view keeps its own mode.
  final ViewMode? viewMode;
  final ValueChanged<ViewMode>? onViewModeChanged;

  /// The Preview / Split / Edit bar. Hidden when a native toolbar owns it.
  final bool showModeBar;

  /// When false, always use the wide layout, even in a narrow window.
  final bool adaptiveLayout;

  /// Opens find from a menu or toolbar outside this view.
  final DocumentSearchController? searchController;

  const EditorSplitView({
    super.key,
    this.initialContent = '',
    this.onChanged,
    this.viewMode,
    this.onViewModeChanged,
    this.showModeBar = true,
    this.adaptiveLayout = true,
    this.searchController,
  });

  @override
  State<EditorSplitView> createState() => _EditorSplitViewState();
}

class _EditorSplitViewState extends State<EditorSplitView>
    with SingleTickerProviderStateMixin {
  late String _content;
  late String _previewContent;
  Timer? _debounce;

  // View mode – default is preview only
  ViewMode _viewMode = ViewMode.previewOnly;

  // Split ratio: fraction of width for the editor pane [0.2 .. 0.8]
  double _splitRatio = 0.5;

  // Tab mode (narrow screens): 0 = Edit, 1 = Preview
  late TabController _tabController;

  // Scroll controllers for synchronized scrolling
  late final ScrollController _editorScrollController;
  late final ScrollController _previewScrollController;

  static const _narrowBreakpoint = 700.0;
  static const _debounceMs = 300;

  late final FocusNode _searchFocus;
  final _searchText = TextEditingController();
  bool _searchOpen = false;
  bool _caseSensitive = false;
  List<SearchMatch> _matches = const [];
  int _matchIndex = 0;

  SearchMatch? get _activeMatch =>
      _matches.isEmpty ? null : _matches[_matchIndex];

  @override
  void initState() {
    super.initState();
    _content = widget.initialContent;
    _previewContent = widget.initialContent;
    _tabController = TabController(length: 2, vsync: this);

    _editorScrollController = ScrollController();
    _previewScrollController = ScrollController();
    _searchFocus = FocusNode(onKeyEvent: _onSearchKey);
    widget.searchController?.addListener(_onSearchCommand);
  }

  @override
  void dispose() {
    widget.searchController?.removeListener(_onSearchCommand);
    _searchFocus.dispose();
    _searchText.dispose();
    _debounce?.cancel();
    _tabController.dispose();
    _editorScrollController.dispose();
    _previewScrollController.dispose();
    super.dispose();
  }

  KeyEventResult _onSearchKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      _closeSearch();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter &&
        HardwareKeyboard.instance.isShiftPressed) {
      _previousMatch();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _onSearchCommand() {
    switch (widget.searchController?.take()) {
      case SearchCommand.open:
        _openSearch();
      case SearchCommand.next:
        _nextMatch();
      case SearchCommand.previous:
        _previousMatch();
      case null:
        break;
    }
  }

  void _openSearch() {
    if (_isNarrow) {
      _tabController.animateTo(0);
    } else if (_effectiveViewMode == ViewMode.previewOnly) {
      _selectViewMode(ViewMode.split);
    }
    setState(() => _searchOpen = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  void _closeSearch() {
    _searchFocus.unfocus();
    setState(() {
      _searchOpen = false;
      _searchText.clear();
      _matches = const [];
      _matchIndex = 0;
    });
  }

  void _updateQuery(String query) {
    final matches = findMatches(_content, query, caseSensitive: _caseSensitive);
    setState(() {
      _matches = matches;
      _matchIndex = 0;
    });
    _scrollPreviewToActiveMatch();
  }

  void _toggleCase() {
    final matches = findMatches(
      _content,
      _searchText.text,
      caseSensitive: !_caseSensitive,
    );
    setState(() {
      _caseSensitive = !_caseSensitive;
      _matches = matches;
      _matchIndex = 0;
    });
    _scrollPreviewToActiveMatch();
  }

  void _nextMatch() {
    if (_matches.isEmpty) return;
    setState(() => _matchIndex = (_matchIndex + 1) % _matches.length);
    _scrollPreviewToActiveMatch();
  }

  void _previousMatch() {
    if (_matches.isEmpty) return;
    setState(
      () => _matchIndex = (_matchIndex - 1 + _matches.length) % _matches.length,
    );
    _scrollPreviewToActiveMatch();
  }

  void _scrollPreviewToActiveMatch() {
    final match = _activeMatch;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || match == null) return;
      final scroll = _previewScrollController;
      if (!scroll.hasClients || _content.isEmpty) return;
      final ratio = match.start / _content.length;
      final target = ratio * scroll.position.maxScrollExtent;
      scroll.jumpTo(target.clamp(0.0, scroll.position.maxScrollExtent));
    });
  }

  ViewMode get _effectiveViewMode => widget.viewMode ?? _viewMode;

  void _selectViewMode(ViewMode mode) {
    widget.onViewModeChanged?.call(mode);
    if (widget.viewMode == null) {
      setState(() => _viewMode = mode);
    }
  }

  @override
  void didUpdateWidget(EditorSplitView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.searchController != oldWidget.searchController) {
      oldWidget.searchController?.removeListener(_onSearchCommand);
      widget.searchController?.addListener(_onSearchCommand);
    }
    if (widget.viewMode != null && widget.viewMode != oldWidget.viewMode) {
      _debounce?.cancel();
      _previewContent = _content;
    }
    if (widget.initialContent != oldWidget.initialContent) {
      _searchOpen = false;
      _searchText.clear();
      _matches = const [];
      _matchIndex = 0;
      setState(() {
        _content = widget.initialContent;
        _previewContent = widget.initialContent;
      });
    }
  }

  // Which pane is actively being scrolled by the user
  String? _activeScroller;

  // ── Synchronized scrolling ───────────────────────────────────────────────

  bool _isNarrow = false;

  bool _handleScrollNotification(
    ScrollNotification notification,
    String source,
  ) {
    if (_isNarrow) return false;

    if (notification is ScrollStartNotification) {
      _activeScroller ??= source;
    } else if (notification is ScrollEndNotification) {
      if (_activeScroller == source) _activeScroller = null;
    }

    if (notification is ScrollUpdateNotification && _activeScroller == source) {
      if (!_editorScrollController.hasClients ||
          !_previewScrollController.hasClients) {
        return false;
      }

      final ePos = _editorScrollController.position;
      final pPos = _previewScrollController.position;
      if (ePos.maxScrollExtent <= 0 || pPos.maxScrollExtent <= 0) return false;

      if (source == 'editor') {
        final ratio = ePos.pixels / ePos.maxScrollExtent;
        _previewScrollController.jumpTo(ratio * pPos.maxScrollExtent);
      } else {
        final ratio = pPos.pixels / pPos.maxScrollExtent;
        _editorScrollController.jumpTo(ratio * ePos.maxScrollExtent);
      }
    }
    return false;
  }

  // ── Editor change ────────────────────────────────────────────────────────

  void _onEditorChanged(String newContent) {
    _content = newContent;
    widget.onChanged?.call(newContent);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: _debounceMs), () {
      if (mounted) setState(() => _previewContent = _content);
    });
  }

  // ── Draggable divider ────────────────────────────────────────────────────

  void _onDividerDrag(DragUpdateDetails details, double totalWidth) {
    setState(() {
      _splitRatio = (_splitRatio + details.delta.dx / totalWidth).clamp(
        0.2,
        0.8,
      );
    });
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow =
            widget.adaptiveLayout && constraints.maxWidth < _narrowBreakpoint;
        _isNarrow = isNarrow;
        return Shortcuts(
          shortcuts: documentSearchShortcuts,
          child: Actions(
            actions: <Type, Action<Intent>>{
              OpenSearchIntent: CallbackAction<OpenSearchIntent>(
                onInvoke: (_) {
                  _openSearch();
                  return null;
                },
              ),
              FindNextIntent: CallbackAction<FindNextIntent>(
                onInvoke: (_) {
                  _nextMatch();
                  return null;
                },
              ),
              FindPreviousIntent: CallbackAction<FindPreviousIntent>(
                onInvoke: (_) {
                  _previousMatch();
                  return null;
                },
              ),
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_searchOpen)
                  DocumentFindBar(
                    controller: _searchText,
                    focusNode: _searchFocus,
                    matchCount: _matches.length,
                    activeIndex: _matchIndex,
                    caseSensitive: _caseSensitive,
                    onChanged: _updateQuery,
                    onNext: _nextMatch,
                    onPrevious: _previousMatch,
                    onToggleCase: _toggleCase,
                    onClose: _closeSearch,
                  ),
                if (!isNarrow && widget.showModeBar) _buildModeBar(),
                Expanded(
                  child: isNarrow
                      ? _buildTabLayout()
                      : AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          switchInCurve: Curves.easeOut,
                          switchOutCurve: Curves.easeIn,
                          child: _buildSplitLayout(constraints.maxWidth),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Top toolbar with Preview / Split / Edit segmented buttons.
  Widget _buildModeBar() {
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      child: Row(
        children: [
          SegmentedButton<ViewMode>(
            style: SegmentedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            ),
            segments: const [
              ButtonSegment(
                value: ViewMode.previewOnly,
                label: Text('Preview'),
                icon: Icon(Icons.visibility_outlined, size: 16),
              ),
              ButtonSegment(
                value: ViewMode.split,
                label: Text('Split'),
                icon: Icon(Icons.vertical_split_outlined, size: 16),
              ),
              ButtonSegment(
                value: ViewMode.editorOnly,
                label: Text('Edit'),
                icon: Icon(Icons.edit_outlined, size: 16),
              ),
            ],
            selected: {_effectiveViewMode},
            onSelectionChanged: (s) => _selectViewMode(s.first),
          ),
        ],
      ),
    );
  }

  /// Tab layout for narrow (single-column) windows.
  Widget _buildTabLayout() {
    return Column(
      children: [
        _NarrowTabBar(controller: _tabController),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              NotificationListener<ScrollNotification>(
                onNotification: (n) => _handleScrollNotification(n, 'editor'),
                child: EditorPane(
                  initialContent: _content,
                  onChanged: _onEditorChanged,
                  scrollController: _editorScrollController,
                  searchMatch: _searchOpen ? _activeMatch : null,
                ),
              ),
              NotificationListener<ScrollNotification>(
                onNotification: (n) => _handleScrollNotification(n, 'preview'),
                child: MarkdownPreview(
                  data: _previewContent,
                  scrollController: _previewScrollController,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Wide-screen layout, respects [_viewMode].
  Widget _buildSplitLayout(double totalWidth) {
    switch (_effectiveViewMode) {
      case ViewMode.previewOnly:
        return MarkdownPreview(
          key: const ValueKey('previewOnly'),
          data: _previewContent,
          scrollController: _previewScrollController,
        );

      case ViewMode.editorOnly:
        return EditorPane(
          key: const ValueKey('editorOnly'),
          initialContent: _content,
          onChanged: _onEditorChanged,
          scrollController: _editorScrollController,
          searchMatch: _searchOpen ? _activeMatch : null,
        );

      case ViewMode.split:
        const dividerWidth = 6.0;
        final availableWidth = totalWidth - dividerWidth;
        final editorWidth = availableWidth * _splitRatio;
        final previewWidth = availableWidth * (1 - _splitRatio);

        return Row(
          key: const ValueKey('split'),
          children: [
            SizedBox(
              width: editorWidth,
              child: NotificationListener<ScrollNotification>(
                onNotification: (n) => _handleScrollNotification(n, 'editor'),
                child: EditorPane(
                  initialContent: _content,
                  onChanged: _onEditorChanged,
                  scrollController: _editorScrollController,
                  searchMatch: _searchOpen ? _activeMatch : null,
                ),
              ),
            ),
            GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragUpdate: (d) => _onDividerDrag(d, totalWidth),
              child: const _SplitDivider(),
            ),
            SizedBox(
              width: previewWidth,
              child: NotificationListener<ScrollNotification>(
                onNotification: (n) => _handleScrollNotification(n, 'preview'),
                child: MarkdownPreview(
                  data: _previewContent,
                  scrollController: _previewScrollController,
                ),
              ),
            ),
          ],
        );
    }
  }
}

// ── Supporting widgets ──────────────────────────────────────────────────────

class _NarrowTabBar extends StatelessWidget {
  final TabController controller;
  const _NarrowTabBar({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: TabBar(
        controller: controller,
        tabs: const [
          Tab(text: 'Edit'),
          Tab(text: 'Preview'),
        ],
      ),
    );
  }
}

class _SplitDivider extends StatelessWidget {
  const _SplitDivider();

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      child: Container(
        width: 6,
        color: Theme.of(context).dividerColor,
        child: Center(
          child: Container(
            width: 2,
            height: 32,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.outlineVariant,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
      ),
    );
  }
}
