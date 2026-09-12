import 'dart:async';
import 'package:flutter/material.dart';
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

  const EditorSplitView({
    super.key,
    this.initialContent = '',
    this.onChanged,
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

  @override
  void initState() {
    super.initState();
    _content = widget.initialContent;
    _previewContent = widget.initialContent;
    _tabController = TabController(length: 2, vsync: this);

    _editorScrollController = ScrollController();
    _previewScrollController = ScrollController();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _tabController.dispose();
    _editorScrollController.dispose();
    _previewScrollController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(EditorSplitView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialContent != oldWidget.initialContent) {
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

  bool _handleScrollNotification(ScrollNotification notification, String source) {
    if (_isNarrow) return false;

    if (notification is ScrollStartNotification) {
      _activeScroller ??= source;
    } else if (notification is ScrollEndNotification) {
      if (_activeScroller == source) _activeScroller = null;
    }

    if (notification is ScrollUpdateNotification && _activeScroller == source) {
      if (!_editorScrollController.hasClients || !_previewScrollController.hasClients) {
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
      _splitRatio =
          (_splitRatio + details.delta.dx / totalWidth).clamp(0.2, 0.8);
    });
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < _narrowBreakpoint;
        _isNarrow = isNarrow;
        return Column(
          children: [
            // Top toolbar: mode switcher
            if (!isNarrow) _buildModeBar(),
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
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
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
            selected: {_viewMode},
            onSelectionChanged: (s) => setState(() => _viewMode = s.first),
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
    switch (_viewMode) {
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
