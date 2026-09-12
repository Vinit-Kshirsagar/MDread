import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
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

  const FileSidebar({
    super.key,
    this.rootPath,
    required this.onFileSelected,
    required this.onFolderOpened,
    this.selectedPath,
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
          return p.basename(a.path).toLowerCase().compareTo(
                p.basename(b.path).toLowerCase(),
              );
        });
    } catch (_) {
      return result;
    }

    for (final entity in children) {
      final name = p.basename(entity.path);
      if (name.startsWith('.')) continue;

      if (entity is Directory) {
        result.add(_TreeEntry(
          path: entity.path,
          name: name,
          isDirectory: true,
          depth: depth,
        ));
        if (!_collapsed.contains(entity.path)) {
          result.addAll(_buildEntries(entity, depth + 1));
        }
      } else if (entity is File) {
        if (name.endsWith('.md') || name.endsWith('.markdown')) {
          result.add(_TreeEntry(
            path: entity.path,
            name: name,
            isDirectory: false,
            depth: depth,
          ));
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
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      width: 220,
      color: colorScheme.surfaceContainerLow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SidebarHeader(
            rootPath: widget.rootPath,
            onOpenFolder: _pickFolder,
          ),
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

    final backgroundColor =
        isSelected ? colorScheme.primaryContainer : Colors.transparent;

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
                  fontWeight:
                      entry.isDirectory ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
