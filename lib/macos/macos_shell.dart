import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:macos_ui/macos_ui.dart';
import 'package:path/path.dart' as p;

import 'package:mdread/core/document_text_scale.dart';
import 'package:mdread/core/recent_files.dart';
import 'package:mdread/drop/drop_shell.dart';
import 'package:mdread/editor/document_search.dart';
import 'package:mdread/editor/editor_split_view.dart';
import 'package:mdread/sidebar/file_sidebar.dart';

const _kToolbarHeight = 52.0;

/// Native macOS window: system menu bar, source-list sidebar, and toolbar.
class MacosDocumentShell extends StatefulWidget {
  final ThemeMode themeMode;
  final VoidCallback onToggleTheme;
  final String? fileName;
  final String? filePath;
  final String content;
  final int fileLoadCount;
  final String? rootPath;
  final ValueChanged<String> onContentChanged;
  final ValueChanged<String> onFileSelected;
  final ValueChanged<String> onFolderOpened;
  final Future<void> Function(String path) onFileDropped;
  final VoidCallback onNewFile;
  final VoidCallback onOpenFile;
  final VoidCallback onOpenFolder;
  final List<RecentFile> recentFiles;
  final VoidCallback onSave;
  final VoidCallback onSaveAs;
  final ValueChanged<String> onStatus;
  final String? notice;

  const MacosDocumentShell({
    super.key,
    required this.themeMode,
    required this.onToggleTheme,
    required this.fileName,
    required this.filePath,
    required this.content,
    required this.fileLoadCount,
    required this.rootPath,
    required this.onContentChanged,
    required this.onFileSelected,
    required this.onFolderOpened,
    required this.onFileDropped,
    required this.onNewFile,
    required this.onOpenFile,
    required this.onOpenFolder,
    this.recentFiles = const [],
    required this.onSave,
    required this.onSaveAs,
    required this.onStatus,
    required this.notice,
  });

  @override
  State<MacosDocumentShell> createState() => _MacosDocumentShellState();
}

class _MacosDocumentShellState extends State<MacosDocumentShell> {
  final _sidebarKey = GlobalKey<_SidebarBridgeState>();
  final _search = DocumentSearchController();
  late final MacosTabController _viewTabs;
  ViewMode _viewMode = ViewMode.previewOnly;
  bool _sidebarShown = true;

  bool get _isDark => widget.themeMode == ThemeMode.dark;

  @override
  void initState() {
    super.initState();
    _viewTabs = MacosTabController(
      initialIndex: _viewMode.index,
      length: ViewMode.values.length,
    );
    _viewTabs.addListener(_onViewTab);
  }

  @override
  void dispose() {
    _viewTabs.removeListener(_onViewTab);
    _viewTabs.dispose();
    _search.dispose();
    super.dispose();
  }

  void _onViewTab() {
    final mode = ViewMode.values[_viewTabs.index];
    if (mode == _viewMode) return;
    setState(() => _viewMode = mode);
  }

  void _setViewMode(ViewMode mode) {
    if (_viewMode != mode) {
      setState(() => _viewMode = mode);
    }
    if (_viewTabs.index != mode.index) {
      _viewTabs.index = mode.index;
    }
  }

  void _toggleSidebar() => _sidebarKey.currentState?.toggle();

  void _onSidebarShown(bool shown) {
    if (!mounted || _sidebarShown == shown) return;
    setState(() => _sidebarShown = shown);
  }

  Future<void> _closeWindow() async {
    try {
      await WindowManipulator.performClose();
    } catch (e) {
      widget.onStatus('Could not close the window');
    }
  }

  Future<void> _showSettings() {
    return showMacosSheet<void>(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        final theme = MacosTheme.of(context);
        final label = theme.brightness == Brightness.dark
            ? const Color(0xFFF2F2F7)
            : const Color(0xFF1C1C1E);
        return MacosSheet(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 180,
            vertical: 120,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Settings',
                  style: theme.typography.title2.copyWith(
                    color: label,
                    decoration: TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Dark Appearance',
                        style: theme.typography.body.copyWith(
                          color: label,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                    MacosSwitch(
                      value: _isDark,
                      onChanged: (_) => widget.onToggleTheme(),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _TextSizeRow(label: label),
                const Spacer(),
                Align(
                  alignment: Alignment.centerRight,
                  child: PushButton(
                    controlSize: ControlSize.large,
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Done'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showHelp() {
    const shortcuts = <(String, String)>[
      ('New', '⌘N'),
      ('Open…', '⌘O'),
      ('Open Folder…', '⇧⌘O'),
      ('Save', '⌘S'),
      ('Save As…', '⇧⌘S'),
      ('Close', '⌘W'),
      ('Settings…', '⌘,'),
      ('Make Text Bigger', '⌘='),
      ('Make Text Smaller', '⌘-'),
      ('Actual Size', '⌘0'),
      ('Find…', '⌘F'),
      ('Find Next', '⌘G'),
      ('Find Previous', '⇧⌘G'),
      ('Show or Hide Sidebar', '⌃⌘S'),
      ('Preview', '⌘1'),
      ('Split View', '⌘2'),
      ('Editor', '⌘3'),
    ];

    return showMacosSheet<void>(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        final theme = MacosTheme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        final label = isDark
            ? const Color(0xFFF2F2F7)
            : const Color(0xFF1C1C1E);
        final secondary = isDark
            ? const Color(0xFFD1D1D6)
            : const Color(0xFF636366);
        return MacosSheet(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 180,
            vertical: 80,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'MDread Help',
                  style: theme.typography.title2.copyWith(
                    color: label,
                    decoration: TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Edit Markdown on the left and read the rendered note on the right. '
                  'Drop a .md file on the window, or open one from Finder.',
                  style: theme.typography.body.copyWith(
                    color: secondary,
                    decoration: TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Shortcuts',
                  style: theme.typography.headline.copyWith(
                    color: label,
                    decoration: TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView(
                    children: [
                      for (final shortcut in shortcuts)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  shortcut.$1,
                                  style: theme.typography.body.copyWith(
                                    color: label,
                                    decoration: TextDecoration.none,
                                  ),
                                ),
                              ),
                              Text(
                                shortcut.$2,
                                style: theme.typography.body.copyWith(
                                  color: secondary,
                                  decoration: TextDecoration.none,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: PushButton(
                    controlSize: ControlSize.large,
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Done'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  List<PlatformMenuItem> _menus() {
    String checked(String label, bool selected) =>
        selected ? '✓ $label' : label;

    return [
      PlatformMenu(
        label: 'MDread',
        menus: [
          const PlatformProvidedMenuItem(
            type: PlatformProvidedMenuItemType.about,
          ),
          PlatformMenuItemGroup(
            members: [
              PlatformMenuItem(
                label: 'Settings…',
                shortcut: const SingleActivator(
                  LogicalKeyboardKey.comma,
                  meta: true,
                ),
                onSelected: _showSettings,
              ),
            ],
          ),
          const PlatformMenuItemGroup(
            members: [
              PlatformProvidedMenuItem(
                type: PlatformProvidedMenuItemType.servicesSubmenu,
              ),
            ],
          ),
          const PlatformMenuItemGroup(
            members: [
              PlatformProvidedMenuItem(type: PlatformProvidedMenuItemType.hide),
              PlatformProvidedMenuItem(
                type: PlatformProvidedMenuItemType.hideOtherApplications,
              ),
              PlatformProvidedMenuItem(
                type: PlatformProvidedMenuItemType.showAllApplications,
              ),
            ],
          ),
          const PlatformMenuItemGroup(
            members: [
              PlatformProvidedMenuItem(type: PlatformProvidedMenuItemType.quit),
            ],
          ),
        ],
      ),
      PlatformMenu(
        label: 'File',
        menus: [
          PlatformMenuItem(
            label: 'New',
            shortcut: const SingleActivator(
              LogicalKeyboardKey.keyN,
              meta: true,
            ),
            onSelected: widget.onNewFile,
          ),
          PlatformMenuItem(
            label: 'Open…',
            shortcut: const SingleActivator(
              LogicalKeyboardKey.keyO,
              meta: true,
            ),
            onSelected: widget.onOpenFile,
          ),
          PlatformMenuItem(
            label: 'Open Folder…',
            shortcut: const SingleActivator(
              LogicalKeyboardKey.keyO,
              meta: true,
              shift: true,
            ),
            onSelected: widget.onOpenFolder,
          ),
          PlatformMenuItemGroup(
            members: [
              PlatformMenuItem(
                label: 'Close',
                shortcut: const SingleActivator(
                  LogicalKeyboardKey.keyW,
                  meta: true,
                ),
                onSelected: _closeWindow,
              ),
              PlatformMenuItem(
                label: 'Save',
                shortcut: const SingleActivator(
                  LogicalKeyboardKey.keyS,
                  meta: true,
                ),
                onSelected: widget.onSave,
              ),
              PlatformMenuItem(
                label: 'Save As…',
                shortcut: const SingleActivator(
                  LogicalKeyboardKey.keyS,
                  meta: true,
                  shift: true,
                ),
                onSelected: widget.onSaveAs,
              ),
            ],
          ),
        ],
      ),
      PlatformMenu(
        label: 'Edit',
        menus: [
          PlatformMenuItemGroup(
            members: [
              const PlatformMenuItem(
                label: 'Undo',
                shortcut: SingleActivator(LogicalKeyboardKey.keyZ, meta: true),
                onSelectedIntent: UndoTextIntent(
                  SelectionChangedCause.keyboard,
                ),
              ),
              const PlatformMenuItem(
                label: 'Redo',
                shortcut: SingleActivator(
                  LogicalKeyboardKey.keyZ,
                  meta: true,
                  shift: true,
                ),
                onSelectedIntent: RedoTextIntent(
                  SelectionChangedCause.keyboard,
                ),
              ),
            ],
          ),
          PlatformMenuItemGroup(
            members: [
              const PlatformMenuItem(
                label: 'Cut',
                shortcut: SingleActivator(LogicalKeyboardKey.keyX, meta: true),
                onSelectedIntent: CopySelectionTextIntent.cut(
                  SelectionChangedCause.keyboard,
                ),
              ),
              const PlatformMenuItem(
                label: 'Copy',
                shortcut: SingleActivator(LogicalKeyboardKey.keyC, meta: true),
                onSelectedIntent: CopySelectionTextIntent.copy,
              ),
              const PlatformMenuItem(
                label: 'Paste',
                shortcut: SingleActivator(LogicalKeyboardKey.keyV, meta: true),
                onSelectedIntent: PasteTextIntent(
                  SelectionChangedCause.keyboard,
                ),
              ),
              const PlatformMenuItem(
                label: 'Select All',
                shortcut: SingleActivator(LogicalKeyboardKey.keyA, meta: true),
                onSelectedIntent: SelectAllTextIntent(
                  SelectionChangedCause.keyboard,
                ),
              ),
            ],
          ),
          PlatformMenuItemGroup(
            members: [
              PlatformMenuItem(
                label: 'Find…',
                shortcut: const SingleActivator(
                  LogicalKeyboardKey.keyF,
                  meta: true,
                ),
                onSelected: _search.open,
              ),
              PlatformMenuItem(
                label: 'Find Next',
                shortcut: const SingleActivator(
                  LogicalKeyboardKey.keyG,
                  meta: true,
                ),
                onSelected: _search.findNext,
              ),
              PlatformMenuItem(
                label: 'Find Previous',
                shortcut: const SingleActivator(
                  LogicalKeyboardKey.keyG,
                  meta: true,
                  shift: true,
                ),
                onSelected: _search.findPrevious,
              ),
            ],
          ),
        ],
      ),
      PlatformMenu(
        label: 'View',
        menus: [
          PlatformMenuItem(
            label: _sidebarShown ? 'Hide Sidebar' : 'Show Sidebar',
            shortcut: const SingleActivator(
              LogicalKeyboardKey.keyS,
              meta: true,
              control: true,
            ),
            onSelected: _toggleSidebar,
          ),
          PlatformMenuItemGroup(
            members: [
              PlatformMenuItem(
                label: 'Make Text Bigger',
                shortcut: const SingleActivator(
                  LogicalKeyboardKey.equal,
                  meta: true,
                ),
                onSelected: () =>
                    DocumentTextScale.maybeOf(context)?.increase(),
              ),
              PlatformMenuItem(
                label: 'Make Text Smaller',
                shortcut: const SingleActivator(
                  LogicalKeyboardKey.minus,
                  meta: true,
                ),
                onSelected: () =>
                    DocumentTextScale.maybeOf(context)?.decrease(),
              ),
              PlatformMenuItem(
                label: 'Actual Size',
                shortcut: const SingleActivator(
                  LogicalKeyboardKey.digit0,
                  meta: true,
                ),
                onSelected: () => DocumentTextScale.maybeOf(context)?.reset(),
              ),
            ],
          ),
          PlatformMenuItemGroup(
            members: [
              PlatformMenuItem(
                label: checked('Preview', _viewMode == ViewMode.previewOnly),
                shortcut: const SingleActivator(
                  LogicalKeyboardKey.digit1,
                  meta: true,
                ),
                onSelected: () => _setViewMode(ViewMode.previewOnly),
              ),
              PlatformMenuItem(
                label: checked('Split View', _viewMode == ViewMode.split),
                shortcut: const SingleActivator(
                  LogicalKeyboardKey.digit2,
                  meta: true,
                ),
                onSelected: () => _setViewMode(ViewMode.split),
              ),
              PlatformMenuItem(
                label: checked('Editor', _viewMode == ViewMode.editorOnly),
                shortcut: const SingleActivator(
                  LogicalKeyboardKey.digit3,
                  meta: true,
                ),
                onSelected: () => _setViewMode(ViewMode.editorOnly),
              ),
            ],
          ),
          const PlatformMenuItemGroup(
            members: [
              PlatformProvidedMenuItem(
                type: PlatformProvidedMenuItemType.toggleFullScreen,
              ),
            ],
          ),
          PlatformMenuItem(
            label: _isDark ? 'Use Light Appearance' : 'Use Dark Appearance',
            onSelected: widget.onToggleTheme,
          ),
        ],
      ),
      const PlatformMenu(
        label: 'Window',
        menus: [
          PlatformMenuItemGroup(
            members: [
              PlatformProvidedMenuItem(
                type: PlatformProvidedMenuItemType.minimizeWindow,
              ),
              PlatformProvidedMenuItem(
                type: PlatformProvidedMenuItemType.zoomWindow,
              ),
            ],
          ),
          PlatformMenuItemGroup(
            members: [
              PlatformProvidedMenuItem(
                type: PlatformProvidedMenuItemType.arrangeWindowsInFront,
              ),
            ],
          ),
        ],
      ),
      PlatformMenu(
        label: 'Help',
        menus: [
          PlatformMenuItem(
            label: 'MDread Help',
            shortcut: const SingleActivator(
              LogicalKeyboardKey.slash,
              meta: true,
              shift: true,
            ),
            onSelected: _showHelp,
          ),
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _isDark;
    final pageColor = isDark
        ? const Color(0xFF0D1117)
        : const Color(0xFFFFFFFF);
    final title = widget.fileName ?? 'MDread';

    return PlatformMenuBar(
      menus: _menus(),
      child: Material(
        type: MaterialType.transparency,
        child: DropShell(
          onFileDropped: widget.onFileDropped,
          child: MacosWindow(
            sidebar: Sidebar(
              minWidth: 180,
              startWidth: 220,
              maxWidth: 360,
              topOffset: _kToolbarHeight,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              top: _FolderCaption(
                title: widget.rootPath == null
                    ? 'Files'
                    : p.basename(widget.rootPath!),
                onOpenFile: widget.onOpenFile,
                onOpenFolder: widget.onOpenFolder,
              ),
              builder: (context, scrollController) {
                return FileSidebar(
                  rootPath: widget.rootPath,
                  selectedPath: widget.filePath,
                  sourceListStyle: true,
                  scrollController: scrollController,
                  recentFiles: widget.recentFiles,
                  onFileSelected: widget.onFileSelected,
                  onFolderOpened: widget.onFolderOpened,
                );
              },
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _MacToolbar(
                  height: _kToolbarHeight,
                  title: title,
                  sidebarShown: _sidebarShown,
                  viewTabs: _viewTabs,
                  onToggleSidebar: _toggleSidebar,
                  onSearch: _search.open,
                  onSave: widget.onSave,
                ),
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Material(
                        color: pageColor,
                        child: EditorSplitView(
                          key: ValueKey(widget.fileLoadCount),
                          initialContent: widget.content,
                          onChanged: widget.onContentChanged,
                          viewMode: _viewMode,
                          onViewModeChanged: _setViewMode,
                          showModeBar: false,
                          adaptiveLayout: false,
                          searchController: _search,
                        ),
                      ),
                      Positioned(
                        width: 0,
                        height: 0,
                        child: _SidebarBridge(
                          key: _sidebarKey,
                          onChanged: _onSidebarShown,
                        ),
                      ),
                      if (widget.notice != null)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 18,
                          child: _NoticeBanner(message: widget.notice!),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MacToolbar extends StatelessWidget {
  final double height;
  final String title;
  final bool sidebarShown;
  final MacosTabController viewTabs;
  final VoidCallback onToggleSidebar;
  final VoidCallback onSearch;
  final VoidCallback onSave;

  const _MacToolbar({
    required this.height,
    required this.title,
    required this.sidebarShown,
    required this.viewTabs,
    required this.onToggleSidebar,
    required this.onSearch,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    final theme = MacosTheme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final titleColor = isDark
        ? const Color(0xFFF2F2F7)
        : const Color(0xFF1C1C1E);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.canvasColor,
        border: Border(bottom: BorderSide(color: theme.dividerColor)),
      ),
      child: SizedBox(
        height: height,
        child: Padding(
          padding: EdgeInsets.only(left: sidebarShown ? 8 : 78, right: 10),
          child: Row(
            children: [
              _ToolbarIconButton(
                icon: CupertinoIcons.sidebar_left,
                tooltip: sidebarShown ? 'Hide Sidebar' : 'Show Sidebar',
                onPressed: onToggleSidebar,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.typography.title3.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.none,
                    color: titleColor,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              _ViewModeSwitch(controller: viewTabs),
              const SizedBox(width: 8),
              _ToolbarIconButton(
                icon: CupertinoIcons.search,
                tooltip: 'Find',
                onPressed: onSearch,
              ),
              _ToolbarIconButton(
                icon: CupertinoIcons.arrow_down_doc,
                tooltip: 'Save',
                onPressed: onSave,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToolbarIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const _ToolbarIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return MacosTooltip(
      message: tooltip,
      child: MacosIconButton(
        icon: MacosIcon(
          icon,
          size: 16,
          color: MacosTheme.brightnessOf(context) == Brightness.dark
              ? const Color(0xFFF2F2F7)
              : const Color(0xFF1C1C1E),
        ),
        backgroundColor: MacosColors.transparent,
        onPressed: onPressed,
        semanticLabel: tooltip,
        boxConstraints: const BoxConstraints(
          minWidth: 28,
          minHeight: 28,
          maxWidth: 32,
          maxHeight: 32,
        ),
      ),
    );
  }
}

class _FolderCaption extends StatelessWidget {
  final String title;
  final VoidCallback onOpenFile;
  final VoidCallback onOpenFolder;

  const _FolderCaption({
    required this.title,
    required this.onOpenFile,
    required this.onOpenFolder,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = MacosTheme.brightnessOf(context) == Brightness.dark;
    final secondary = isDark
        ? const Color(0xFFD1D1D6)
        : const Color(0xFF636366);
    return ColoredBox(
      color: isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE8E8ED),
      child: SizedBox(
        height: 28,
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: secondary,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
            MacosTooltip(
              message: 'Open File',
              child: MacosIconButton(
                icon: MacosIcon(
                  CupertinoIcons.doc,
                  size: 14,
                  color: isDark
                      ? const Color(0xFFF2F2F7)
                      : const Color(0xFF1C1C1E),
                ),
                backgroundColor: MacosColors.transparent,
                onPressed: onOpenFile,
                semanticLabel: 'Open File',
                boxConstraints: const BoxConstraints(
                  minWidth: 22,
                  minHeight: 22,
                  maxWidth: 26,
                  maxHeight: 26,
                ),
              ),
            ),
            MacosTooltip(
              message: 'Open Folder',
              child: MacosIconButton(
                icon: MacosIcon(
                  CupertinoIcons.folder_open,
                  size: 14,
                  color: isDark
                      ? const Color(0xFFF2F2F7)
                      : const Color(0xFF1C1C1E),
                ),
                backgroundColor: MacosColors.transparent,
                onPressed: onOpenFolder,
                semanticLabel: 'Open Folder',
                boxConstraints: const BoxConstraints(
                  minWidth: 22,
                  minHeight: 22,
                  maxWidth: 26,
                  maxHeight: 26,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TextSizeRow extends StatelessWidget {
  final Color label;

  const _TextSizeRow({required this.label});

  @override
  Widget build(BuildContext context) {
    final scale = DocumentTextScale.maybeOf(context);
    final percent = scale?.percent ?? 100;
    final theme = MacosTheme.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            'Text Size',
            style: theme.typography.body.copyWith(
              color: label,
              decoration: TextDecoration.none,
            ),
          ),
        ),
        MacosIconButton(
          icon: Icon(CupertinoIcons.minus, size: 14, color: label),
          backgroundColor: MacosColors.transparent,
          semanticLabel: 'Make Text Smaller',
          onPressed: percent <= textScaleSteps.first ? null : scale?.decrease,
        ),
        SizedBox(
          width: 48,
          child: Text(
            '$percent%',
            textAlign: TextAlign.center,
            style: theme.typography.body.copyWith(
              color: label,
              decoration: TextDecoration.none,
            ),
          ),
        ),
        MacosIconButton(
          icon: Icon(CupertinoIcons.plus, size: 14, color: label),
          backgroundColor: MacosColors.transparent,
          semanticLabel: 'Make Text Bigger',
          onPressed: percent >= textScaleSteps.last ? null : scale?.increase,
        ),
      ],
    );
  }
}

class _ViewModeSwitch extends StatelessWidget {
  final MacosTabController controller;

  const _ViewModeSwitch({required this.controller});

  @override
  Widget build(BuildContext context) {
    final isDark = MacosTheme.brightnessOf(context) == Brightness.dark;
    const labels = ['Preview', 'Split', 'Edit'];
    final track = isDark ? const Color(0xFF3A3A3C) : const Color(0xFFE3E3E8);
    final selectedFill = isDark
        ? const Color(0xFF636366)
        : const Color(0xFFFFFFFF);
    final label = isDark ? const Color(0xFFF2F2F7) : const Color(0xFF1C1C1E);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: track,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < labels.length; i++)
              _ViewModeSegment(
                label: labels[i],
                selected: controller.index == i,
                fill: selectedFill,
                textColor: label,
                onTap: () => controller.index = i,
              ),
          ],
        ),
      ),
    );
  }
}

class _ViewModeSegment extends StatelessWidget {
  final String label;
  final bool selected;
  final Color fill;
  final Color textColor;
  final VoidCallback onTap;

  const _ViewModeSegment({
    required this.label,
    required this.selected,
    required this.fill,
    required this.textColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: selected ? fill : const Color(0x00000000),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: textColor,
              decoration: TextDecoration.none,
            ),
          ),
        ),
      ),
    );
  }
}

class _NoticeBanner extends StatelessWidget {
  final String message;

  const _NoticeBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = MacosTheme.of(context);
    final background = theme.brightness == Brightness.dark
        ? const Color(0xF02C2C2E)
        : const Color(0xF0F4F4F6);
    final foreground = theme.brightness == Brightness.dark
        ? const Color(0xFFF2F2F7)
        : const Color(0xFF1C1C1E);
    return IgnorePointer(
      child: Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(8),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 16,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(
              message,
              style: theme.typography.body.copyWith(
                color: foreground,
                fontSize: 13,
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SidebarBridge extends StatefulWidget {
  final ValueChanged<bool> onChanged;

  const _SidebarBridge({super.key, required this.onChanged});

  @override
  State<_SidebarBridge> createState() => _SidebarBridgeState();
}

class _SidebarBridgeState extends State<_SidebarBridge> {
  bool? _shown;

  void toggle() => MacosWindowScope.of(context).toggleSidebar();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shown = MacosWindowScope.of(context).isSidebarShown;
    if (_shown == shown) return;
    _shown = shown;
    final notify = widget.onChanged;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) notify(shown);
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
