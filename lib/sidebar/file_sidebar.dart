import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:mdread/core/recent_files.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:macos_ui/macos_ui.dart';
import 'package:path/path.dart' as p;

/// A VS Code-style sidebar that shows a directory tree of .md/.markdown files.
class FileSidebar extends StatefulWidget {
  /// Root directory to display. If null, shows an "Open Folder" prompt.
  final String? rootPath;

  /// Called when the user selects a file from the tree.
  final ValueChanged<String> onFileSelected;

  /// Called when the user opens a new folder via the button.
  final ValueChanged<String> onFolderOpened;

  /// The currently open file path (highlighted in the tree).
  final String? selectedPath;

  /// Finder-style source list. Used inside the macOS window sidebar.
  final bool sourceListStyle;

  /// Scroll controller from [Sidebar] so the macOS scrollbar tracks the list.
  final ScrollController? scrollController;

  /// Files opened recently. Shown above the folder tree on macOS.
  final List<RecentFile> recentFiles;

  const FileSidebar({
    super.key,
    this.rootPath,
    required this.onFileSelected,
    required this.onFolderOpened,
    this.selectedPath,
    this.sourceListStyle = false,
    this.scrollController,
    this.recentFiles = const [],
  });

  @override
  State<FileSidebar> createState() => _FileSidebarState();
}

class _FileSidebarState extends State<FileSidebar> {
  /// Which directory paths are collapsed by the user.
  final Set<String> _collapsed = {};

  /// Flat, sorted list of entries built from the root directory.
  List<_TreeEntry> _entries = [];

  @override
  void initState() {
    super.initState();
    _rebuildTree();
  }

  @override
  void didUpdateWidget(FileSidebar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rootPath != widget.rootPath) {
      _collapsed.clear();
      _rebuildTree();
    }
  }

  void _rebuildTree() {
    if (widget.rootPath == null) {
      _entries = [];
      return;
    }
    final dir = Directory(widget.rootPath!);
    if (!dir.existsSync()) {
      _entries = [];
      return;
    }
    _entries = _buildEntries(dir, 0);
  }

  List<_TreeEntry> _buildEntries(Directory dir, int depth) {
    final List<_TreeEntry> result = [];
    final List<FileSystemEntity> children;
    try {
      children = dir.listSync()
        ..sort((a, b) {
          final aIsDir = a is Directory;
          final bIsDir = b is Directory;
          if (aIsDir && !bIsDir) return -1;
          if (!aIsDir && bIsDir) return 1;
          return p
              .basename(a.path)
              .toLowerCase()
              .compareTo(p.basename(b.path).toLowerCase());
        });
    } catch (_) {
      return result;
    }

    for (final entity in children) {
      final name = p.basename(entity.path);
      if (name.startsWith('.')) continue;

      if (entity is Directory) {
        result.add(
          _TreeEntry(
            path: entity.path,
            name: name,
            isDirectory: true,
            depth: depth,
          ),
        );
        if (!_collapsed.contains(entity.path)) {
          result.addAll(_buildEntries(entity, depth + 1));
        }
      } else if (entity is File) {
        if (name.endsWith('.md') || name.endsWith('.markdown')) {
          result.add(
            _TreeEntry(
              path: entity.path,
              name: name,
              isDirectory: false,
              depth: depth,
            ),
          );
        }
      }
    }
    return result;
  }

  Future<void> _pickFolder() async {
    final dirPath = await FilePicker.platform.getDirectoryPath(
      dialogTitle: 'Open Folder',
    );
    if (dirPath != null && mounted) {
      widget.onFolderOpened(dirPath);
    }
  }

  void _toggleDir(String dirPath) {
    setState(() {
      if (_collapsed.contains(dirPath)) {
        _collapsed.remove(dirPath);
      } else {
        _collapsed.add(dirPath);
      }
      _rebuildTree();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.sourceListStyle) return _buildSourceList(context);

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      width: 220,
      color: colorScheme.surfaceContainerLow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SidebarHeader(rootPath: widget.rootPath, onOpenFolder: _pickFolder),
          const Divider(height: 1),
          if (widget.rootPath == null)
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Text(
                    'Open a folder to browse files',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            )
          else
            Expanded(
              child: _entries.isEmpty
                  ? Center(
                      child: Text(
                        'No .md files found',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: _entries.length,
                      itemBuilder: (context, index) {
                        final entry = _entries[index];
                        return _TreeRow(
                          entry: entry,
                          isSelected: entry.path == widget.selectedPath,
                          isCollapsed: _collapsed.contains(entry.path),
                          onTap: () {
                            if (entry.isDirectory) {
                              _toggleDir(entry.path);
                            } else {
                              widget.onFileSelected(entry.path);
                            }
                          },
                        );
                      },
                    ),
            ),
        ],
      ),
    );
  }

  Widget _buildSourceList(BuildContext context) {
    final theme = MacosTheme.of(context);
    final colors = _SourceColors.of(context);
    final tiles = <Widget>[];

    if (widget.recentFiles.isNotEmpty) {
      tiles.add(_sectionLabel(context, 'Recent'));
      for (final recent in widget.recentFiles) {
        tiles.add(
          _SourceListRow(
            entry: _TreeEntry(
              path: recent.path,
              name: recent.name,
              isDirectory: false,
              depth: 0,
            ),
            isSelected: recent.path == widget.selectedPath,
            isCollapsed: false,
            onTap: () => widget.onFileSelected(recent.path),
          ),
        );
      }
    }

    if (widget.rootPath != null) {
      tiles.add(_sectionLabel(context, p.basename(widget.rootPath!)));
      if (_entries.isEmpty) {
        tiles.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Text(
              'No Markdown files in this folder.',
              textAlign: TextAlign.center,
              style: theme.typography.body.copyWith(
                color: colors.secondary,
                fontSize: 12,
                decoration: TextDecoration.none,
              ),
            ),
          ),
        );
      } else {
        for (final entry in _entries) {
          tiles.add(
            _SourceListRow(
              entry: entry,
              isSelected: entry.path == widget.selectedPath,
              isCollapsed: _collapsed.contains(entry.path),
              onTap: () {
                if (entry.isDirectory) {
                  _toggleDir(entry.path);
                } else {
                  widget.onFileSelected(entry.path);
                }
              },
            ),
          );
        }
      }
    } else if (widget.recentFiles.isEmpty) {
      tiles.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 28, 12, 12),
          child: Text(
            'Open a file, or open a folder to browse its Markdown files.',
            textAlign: TextAlign.center,
            style: theme.typography.body.copyWith(
              color: colors.secondary,
              fontSize: 12,
              decoration: TextDecoration.none,
            ),
          ),
        ),
      );
    }

    return ColoredBox(
      color: colors.background,
      child: ListView(
        controller: widget.scrollController,
        primary: false,
        padding: const EdgeInsets.only(top: 4, bottom: 8),
        children: tiles,
      ),
    );
  }

  Widget _sectionLabel(BuildContext context, String title) {
    final colors = _SourceColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 12, 8, 4),
      child: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: colors.secondary,
          decoration: TextDecoration.none,
        ),
      ),
    );
  }
}

class _SourceColors {
  final Color background;
  final Color label;
  final Color secondary;

  const _SourceColors({
    required this.background,
    required this.label,
    required this.secondary,
  });

  static _SourceColors of(BuildContext context) {
    final isDark = MacosTheme.of(context).brightness == Brightness.dark;
    if (isDark) {
      return const _SourceColors(
        background: Color(0xFF2C2C2E),
        label: Color(0xFFF2F2F7),
        secondary: Color(0xFFD1D1D6),
      );
    }
    return const _SourceColors(
      background: Color(0xFFE8E8ED),
      label: Color(0xFF1C1C1E),
      secondary: Color(0xFF636366),
    );
  }
}

class _TreeEntry {
  final String path;
  final String name;
  final bool isDirectory;
  final int depth;

  const _TreeEntry({
    required this.path,
    required this.name,
    required this.isDirectory,
    required this.depth,
  });
}

class _SidebarHeader extends StatelessWidget {
  final String? rootPath;
  final VoidCallback onOpenFolder;

  const _SidebarHeader({required this.rootPath, required this.onOpenFolder});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 6.0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              rootPath != null ? p.basename(rootPath!) : 'EXPLORER',
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.folder_open_outlined, size: 16),
            tooltip: 'Open Folder',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            onPressed: onOpenFolder,
          ),
        ],
      ),
    );
  }
}

class _TreeRow extends StatelessWidget {
  final _TreeEntry entry;
  final bool isSelected;
  final bool isCollapsed;
  final VoidCallback onTap;

  const _TreeRow({
    required this.entry,
    required this.isSelected,
    required this.isCollapsed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final backgroundColor = isSelected
        ? colorScheme.primaryContainer
        : Colors.transparent;

    final textColor = isSelected
        ? colorScheme.onPrimaryContainer
        : colorScheme.onSurface;

    return InkWell(
      onTap: onTap,
      child: Container(
        color: backgroundColor,
        padding: EdgeInsets.only(
          left: 8.0 + entry.depth * 16.0,
          right: 8.0,
          top: 3.0,
          bottom: 3.0,
        ),
        child: Row(
          children: [
            if (entry.isDirectory) ...[
              Icon(
                isCollapsed
                    ? Icons.chevron_right_rounded
                    : Icons.expand_more_rounded,
                size: 16,
                color: textColor,
              ),
              const SizedBox(width: 2),
              Icon(
                isCollapsed
                    ? Icons.folder_outlined
                    : Icons.folder_open_outlined,
                size: 15,
                color: colorScheme.primary,
              ),
            ] else ...[
              const SizedBox(width: 18),
              Icon(
                Icons.description_outlined,
                size: 15,
                color: colorScheme.secondary,
              ),
            ],
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                entry.name,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: textColor,
                  fontWeight: entry.isDirectory
                      ? FontWeight.w600
                      : FontWeight.normal,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SourceListRow extends StatefulWidget {
  final _TreeEntry entry;
  final bool isSelected;
  final bool isCollapsed;
  final VoidCallback onTap;

  const _SourceListRow({
    required this.entry,
    required this.isSelected,
    required this.isCollapsed,
    required this.onTap,
  });

  @override
  State<_SourceListRow> createState() => _SourceListRowState();
}

class _SourceListRowState extends State<_SourceListRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = MacosTheme.of(context);
    final colors = _SourceColors.of(context);
    final label = colors.label;
    final secondary = colors.secondary;
    final accent = theme.primaryColor;
    final selected = widget.isSelected && !widget.entry.isDirectory;
    final hover = theme.brightness == Brightness.dark
        ? const Color(0x18FFFFFF)
        : const Color(0x14000000);

    final Color background;
    if (selected) {
      background = accent;
    } else if (_hovered) {
      background = hover;
    } else {
      background = const Color(0x00000000);
    }

    final Color foreground = selected ? Colors.white : label;
    final Color iconColor = selected
        ? Colors.white
        : widget.entry.isDirectory
        ? const Color(0xFF4C8DFF)
        : secondary;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(5),
            ),
            child: Padding(
              padding: EdgeInsets.only(
                left: 4.0 + widget.entry.depth * 14.0,
                right: 6,
                top: 3,
                bottom: 3,
              ),
              child: Row(
                children: [
                  if (widget.entry.isDirectory) ...[
                    Icon(
                      widget.isCollapsed
                          ? CupertinoIcons.chevron_right
                          : CupertinoIcons.chevron_down,
                      size: 10,
                      color: selected ? Colors.white : secondary,
                    ),
                    const SizedBox(width: 4),
                  ] else
                    const SizedBox(width: 14),
                  Icon(
                    widget.entry.isDirectory
                        ? CupertinoIcons.folder
                        : CupertinoIcons.doc_text,
                    size: 14,
                    color: iconColor,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      widget.entry.name,
                      overflow: TextOverflow.ellipsis,
                      style: theme.typography.body.copyWith(
                        fontSize: 13,
                        height: 1.2,
                        color: foreground,
                        decoration: TextDecoration.none,
                        fontWeight: selected
                            ? FontWeight.w500
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
