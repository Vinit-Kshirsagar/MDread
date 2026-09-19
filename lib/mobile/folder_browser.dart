import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

/// Collapsible folder-tree browser optimised for mobile touch screens.
/// Shows .md / .markdown files AND all subdirectories so users can navigate the tree.
/// Handles Android's scoped-storage by resolving real filesystem paths.
class MobileFolderBrowser extends StatefulWidget {
  /// Root directory to display. If null, shows an "Open Folder" prompt.
  final String? rootPath;

  /// Currently open file path (highlighted in the tree).
  final String? selectedPath;

  /// Called when the user taps a file.
  final ValueChanged<String> onFileSelected;

  /// Called when the user opens a new folder.
  final ValueChanged<String> onFolderOpened;

  const MobileFolderBrowser({
    super.key,
    this.rootPath,
    this.selectedPath,
    required this.onFileSelected,
    required this.onFolderOpened,
  });

  @override
  State<MobileFolderBrowser> createState() => _MobileFolderBrowserState();
}

class _MobileFolderBrowserState extends State<MobileFolderBrowser> {
  // Directories that are currently COLLAPSED (default: all expanded)
  final Set<String> _collapsed = {};
  List<_TreeEntry> _allEntries = [];
  List<_TreeEntry> _filteredEntries = [];
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _isScanning = false;
  String? _scanError;

  static const _intentChannel = MethodChannel('com.example.mdread/intent');

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    if (widget.rootPath != null) {
      _scanDirectory(widget.rootPath!);
    }
  }

  @override
  void didUpdateWidget(MobileFolderBrowser oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rootPath != widget.rootPath && widget.rootPath != null) {
      _collapsed.clear();
      _scanDirectory(widget.rootPath!);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    setState(() {
      _searchQuery = _searchController.text.trim().toLowerCase();
      _applyFilter();
    });
  }

  // ── Real-path resolution ──────────────────────────────────────────────────

  /// Returns true if [path] looks like an Android content URI (not a real path).
  bool _isContentUri(String path) =>
      path.startsWith('content://') || path.startsWith('/tree/');

  /// Tries to convert a content URI to a real filesystem path by asking native.
  /// Falls back to external storage root if the URI can't be resolved.
  Future<String?> _resolveToRealPath(String path) async {
    if (!_isContentUri(path)) return path; // already a real path

    // Extract real path from common content URI patterns like:
    // content://com.android.externalstorage.documents/tree/primary:Documents
    try {
      final uri = Uri.parse(path);
      final segments = uri.pathSegments;
      // pathSegments of tree URI: ['tree', 'primary:Something']
      if (segments.length >= 2) {
        final treeId = segments.last; // e.g. "primary:Documents"
        final colon = treeId.indexOf(':');
        if (colon != -1) {
          final volume = treeId.substring(0, colon);   // "primary"
          final relative = treeId.substring(colon + 1); // "Documents"
          final storagePath = await _intentChannel
              .invokeMethod<String>('getExternalStoragePath');
          if (storagePath != null) {
            final resolved = volume == 'primary'
                ? p.join(storagePath, relative)
                : '/storage/$volume/$relative';
            if (Directory(resolved).existsSync()) return resolved;
          }
        }
      }
    } catch (_) {}

    // Last resort: return external storage root so user can navigate from there
    try {
      return await _intentChannel.invokeMethod<String>('getExternalStoragePath');
    } catch (_) {
      return null;
    }
  }

  // ── Directory scanning ────────────────────────────────────────────────────

  Future<void> _scanDirectory(String rawPath) async {
    setState(() {
      _isScanning = true;
      _scanError = null;
      _allEntries = [];
      _filteredEntries = [];
    });

    // Resolve content URIs → real paths
    final realPath = await _resolveToRealPath(rawPath);

    if (realPath == null) {
      setState(() {
        _isScanning = false;
        _scanError = 'Could not access this folder.\n'
            'Please grant storage permission in Settings → Apps → MDread → Permissions.';
      });
      return;
    }

    // If the resolved path differs from what we told the parent, update it
    if (realPath != rawPath && mounted) {
      widget.onFolderOpened(realPath);
      // The didUpdateWidget will re-trigger, so bail here
      return;
    }

    final dir = Directory(realPath);
    if (!dir.existsSync()) {
      setState(() {
        _isScanning = false;
        _scanError = 'Folder not found: $realPath';
      });
      return;
    }

    try {
      final entries = await _buildEntriesAsync(dir, 0);
      if (!mounted) return;
      setState(() {
        _allEntries = entries;
        _isScanning = false;
        _applyFilter();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isScanning = false;
        _scanError = 'Could not read folder: $e';
      });
    }
  }

  /// Builds the tree entries asynchronously to avoid blocking the UI.
  Future<List<_TreeEntry>> _buildEntriesAsync(Directory dir, int depth) async {
    return await Future(() => _buildEntries(dir, depth));
  }

  List<_TreeEntry> _buildEntries(Directory dir, int depth) {
    final result = <_TreeEntry>[];
    List<FileSystemEntity> children;
    try {
      children = dir.listSync(followLinks: false)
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
      // Skip hidden files/folders
      if (name.startsWith('.')) continue;

      if (entity is Directory) {
        result.add(_TreeEntry(
          path: entity.path,
          name: name,
          isDirectory: true,
          depth: depth,
        ));
        // Recurse into subdirectory only if it's not collapsed
        if (!_collapsed.contains(entity.path)) {
          result.addAll(_buildEntries(entity, depth + 1));
        }
      } else if (entity is File) {
        final lower = name.toLowerCase();
        if (lower.endsWith('.md') || lower.endsWith('.markdown')) {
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

  void _applyFilter() {
    if (_searchQuery.isEmpty) {
      _filteredEntries = List.from(_allEntries);
    } else {
      // When searching: flatten and show all matching files at depth 0
      _filteredEntries = _allEntries
          .where((e) =>
              !e.isDirectory &&
              e.name.toLowerCase().contains(_searchQuery))
          .map((e) => _TreeEntry(
                path: e.path,
                name: e.name,
                isDirectory: false,
                depth: 0,
              ))
          .toList();
    }
  }

  Future<void> _pickFolder() async {
    // On Android, getDirectoryPath may return a content URI.
    // We pass it through _resolveToRealPath in _scanDirectory.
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
    });
    // Rebuild tree with updated collapse state (sync is fine, already loaded)
    if (widget.rootPath != null) {
      _rebuildFromCache();
    }
  }

  void _rebuildFromCache() {
    // Re-run the synchronous build with updated _collapsed set
    // (data is already in memory from the last scan)
    if (widget.rootPath == null) return;
    final dir = Directory(widget.rootPath!);
    if (!dir.existsSync()) return;
    setState(() {
      _allEntries = _buildEntries(dir, 0);
      _applyFilter();
    });
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      children: [
        // Drawer header
        DrawerHeader(
          decoration: BoxDecoration(color: colorScheme.primaryContainer),
          margin: EdgeInsets.zero,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.folder_outlined,
                      color: colorScheme.onPrimaryContainer, size: 28),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.rootPath != null
                          ? p.basename(widget.rootPath!)
                          : 'Files',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  // Refresh button
                  if (widget.rootPath != null)
                    IconButton(
                      icon: Icon(Icons.refresh_rounded,
                          color: colorScheme.onPrimaryContainer, size: 20),
                      tooltip: 'Refresh',
                      onPressed: () => _scanDirectory(widget.rootPath!),
                    ),
                ],
              ),
              if (widget.rootPath != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    widget.rootPath!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onPrimaryContainer.withAlpha(180),
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 2,
                  ),
                ),
              const Spacer(),
              FilledButton.tonalIcon(
                onPressed: _pickFolder,
                icon: const Icon(Icons.folder_open_outlined, size: 18),
                label: const Text('Open Folder'),
                style: FilledButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ),
        ),

        // Search bar
        if (widget.rootPath != null) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search files…',
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: _searchController.clear,
                      )
                    : null,
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          const Divider(height: 1),
        ],

        // Body: loading / error / empty / tree
        Expanded(
          child: widget.rootPath == null
              ? _buildNoFolderState(theme, colorScheme)
              : _isScanning
                  ? const Center(child: CircularProgressIndicator())
                  : _scanError != null
                      ? _buildErrorState(theme, colorScheme)
                      : _filteredEntries.isEmpty
                          ? _buildEmptyState(theme, colorScheme)
                          : ListView.builder(
                              padding: const EdgeInsets.only(bottom: 24),
                              physics: const BouncingScrollPhysics(
                                parent: AlwaysScrollableScrollPhysics(),
                              ),
                              itemCount: _filteredEntries.length,
                              itemBuilder: (context, index) {
                                final entry = _filteredEntries[index];
                                return _MobileTreeRow(
                                  entry: entry,
                                  isSelected:
                                      entry.path == widget.selectedPath,
                                  isCollapsed:
                                      _collapsed.contains(entry.path),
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
    );
  }

  Widget _buildNoFolderState(ThemeData theme, ColorScheme colorScheme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.folder_open_outlined,
                size: 64, color: colorScheme.onSurfaceVariant.withAlpha(100)),
            const SizedBox(height: 16),
            Text('No folder opened',
                style: theme.textTheme.titleMedium
                    ?.copyWith(color: colorScheme.onSurfaceVariant)),
            const SizedBox(height: 8),
            Text(
              'Open a folder to browse your markdown files',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: colorScheme.onSurfaceVariant.withAlpha(180)),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _pickFolder,
              icon: const Icon(Icons.folder_open_outlined),
              label: const Text('Open Folder'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(ThemeData theme, ColorScheme colorScheme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline_rounded,
                size: 48, color: colorScheme.error),
            const SizedBox(height: 12),
            Text(
              _scanError!,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => _scanDirectory(widget.rootPath!),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _pickFolder,
              icon: const Icon(Icons.folder_open_outlined),
              label: const Text('Open Different Folder'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme, ColorScheme colorScheme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search_off_outlined,
                size: 48,
                color: colorScheme.onSurfaceVariant.withAlpha(120)),
            const SizedBox(height: 12),
            Text(
              _searchQuery.isNotEmpty
                  ? 'No files matching "$_searchQuery"'
                  : 'No .md files found in this folder\nor its subfolders',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: colorScheme.onSurfaceVariant),
            ),
            if (_searchQuery.isEmpty) ...[
              const SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed: _pickFolder,
                icon: const Icon(Icons.folder_open_outlined),
                label: const Text('Open Different Folder'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Data model ────────────────────────────────────────────────────────────────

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

// ── Tree row widget ───────────────────────────────────────────────────────────

class _MobileTreeRow extends StatelessWidget {
  final _TreeEntry entry;
  final bool isSelected;
  final bool isCollapsed;
  final VoidCallback onTap;

  const _MobileTreeRow({
    required this.entry,
    required this.isSelected,
    required this.isCollapsed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final bgColor =
        isSelected ? colorScheme.primaryContainer : Colors.transparent;
    final textColor =
        isSelected ? colorScheme.onPrimaryContainer : colorScheme.onSurface;

    return InkWell(
      onTap: onTap,
      child: Container(
        color: bgColor,
        constraints: const BoxConstraints(minHeight: 48),
        padding: EdgeInsets.only(
          left: 12.0 + entry.depth * 18.0,
          right: 12.0,
          top: 4.0,
          bottom: 4.0,
        ),
        child: Row(
          children: [
            if (entry.isDirectory) ...[
              AnimatedRotation(
                turns: isCollapsed ? 0 : 0.25,
                duration: const Duration(milliseconds: 200),
                child: Icon(Icons.chevron_right_rounded,
                    size: 20, color: textColor),
              ),
              const SizedBox(width: 4),
              Icon(
                isCollapsed
                    ? Icons.folder_outlined
                    : Icons.folder_open_outlined,
                size: 18,
                color: colorScheme.primary,
              ),
            ] else ...[
              const SizedBox(width: 24),
              Icon(Icons.description_outlined,
                  size: 18, color: colorScheme.secondary),
            ],
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                entry.name,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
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
