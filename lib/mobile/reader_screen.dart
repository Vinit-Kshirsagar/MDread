import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:mdread/core/document_text_scale.dart';

import '../editor/document_search.dart';
import '../editor/editor_split_view.dart';
import 'folder_browser.dart';

/// Full-screen reader/editor shown after the user opens a file or folder.
/// Features a Drawer-based collapsible sidebar for browsing the folder tree.
class MobileReaderScreen extends StatefulWidget {
  /// Initial markdown content to display.
  final String content;

  /// File name shown in the app bar (null means "untitled" / folder mode).
  final String? fileName;

  /// Absolute path of the current file (null if opened via bytes / shared).
  final String? filePath;

  /// If the user opened a folder (not a specific file), this is set.
  final String? initialFolderPath;

  final ThemeMode themeMode;
  final VoidCallback onToggleTheme;

  /// Called when a file is saved (provides the save path, or null on share).
  final void Function(String? savedPath)? onFileSaved;

  const MobileReaderScreen({
    super.key,
    required this.content,
    required this.fileName,
    required this.filePath,
    this.initialFolderPath,
    required this.themeMode,
    required this.onToggleTheme,
    this.onFileSaved,
  });

  @override
  State<MobileReaderScreen> createState() => _MobileReaderScreenState();
}

class _MobileReaderScreenState extends State<MobileReaderScreen> {
  late String _content;
  late String? _currentFilePath;
  late String? _currentFileName;
  late String? _sidebarFolderPath;

  /// Incremented each time a new file is loaded to recreate EditorSplitView.
  int _fileLoadCount = 0;

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final _search = DocumentSearchController();

  @override
  void initState() {
    super.initState();
    _content = widget.content;
    _currentFilePath = widget.filePath;
    _currentFileName = widget.fileName;
    // Infer sidebar folder from file path or explicit folder param
    _sidebarFolderPath =
        widget.initialFolderPath ??
        (widget.filePath != null ? p.dirname(widget.filePath!) : null);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  // ── File operations ────────────────────────────────────────────────────

  Future<void> _openFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['md', 'markdown', 'txt'],
        allowMultiple: false,
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final picked = result.files.first;

      String content;
      if (picked.bytes != null && picked.bytes!.isNotEmpty) {
        content = const Utf8Decoder(
          allowMalformed: true,
        ).convert(picked.bytes!);
      } else if (picked.path != null) {
        content = await File(picked.path!).readAsString();
      } else {
        _showSnack('Could not read file');
        return;
      }

      if (!mounted) return;
      setState(() {
        _currentFilePath = picked.path;
        _currentFileName = picked.name;
        _content = content;
        _fileLoadCount++;
        if (picked.path != null) {
          _sidebarFolderPath ??= p.dirname(picked.path!);
        }
      });
      widget.onFileSaved?.call(picked.path);
    } catch (e) {
      _showSnack('Failed to open: $e');
    }
  }

  Future<void> _loadFilePath(String filePath) async {
    try {
      final content = await File(filePath).readAsString();
      if (!mounted) return;
      setState(() {
        _currentFilePath = filePath;
        _currentFileName = p.basename(filePath);
        _content = content;
        _fileLoadCount++;
      });
    } catch (e) {
      _showSnack('Failed to open: $e');
    }
  }

  Future<void> _shareFile() async {
    try {
      final dir = await getTemporaryDirectory();
      final name = _currentFileName ?? 'document.md';
      final tmp = File('${dir.path}/$name');
      await tmp.writeAsString(_content);
      await Share.shareXFiles([
        XFile(tmp.path, mimeType: 'text/markdown'),
      ], subject: name);
    } catch (e) {
      _showSnack('Failed to export: $e');
    }
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  // ── Build ──────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark = widget.themeMode == ThemeMode.dark;
    final hasFile = _currentFileName != null;

    return Scaffold(
      key: _scaffoldKey,
      appBar: AppBar(
        // Back button navigates to home screen
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: 'Back to Home',
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          hasFile ? _currentFileName! : 'MDread',
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        actions: [
          // Open file picker
          PopupMenuButton<int>(
            tooltip: 'Text Size',
            icon: const Icon(Icons.format_size),
            initialValue: DocumentTextScale.maybeOf(context)?.percent,
            onSelected: (percent) {
              DocumentTextScale.maybeOf(context)?.select(percent);
            },
            itemBuilder: (context) => [
              for (final step in textScaleSteps)
                PopupMenuItem(value: step, child: Text('$step%')),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: 'Find',
            onPressed: _search.open,
          ),
          IconButton(
            icon: const Icon(Icons.folder_open_outlined),
            tooltip: 'Open File',
            onPressed: _openFile,
          ),
          // Share / Export
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: 'Share / Export',
            onPressed: _shareFile,
          ),
          // Theme toggle
          IconButton(
            icon: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            ),
            tooltip: isDark ? 'Light Mode' : 'Dark Mode',
            onPressed: widget.onToggleTheme,
          ),
          // Sidebar toggle (opens drawer)
          IconButton(
            icon: const Icon(Icons.menu_rounded),
            tooltip: 'Toggle File Browser',
            onPressed: () {
              if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
                Navigator.of(context).pop();
              } else {
                _scaffoldKey.currentState?.openDrawer();
              }
            },
          ),
        ],
      ),

      // ── Collapsible sidebar as a Drawer ──────────────────────────────
      drawer: Drawer(
        width: MediaQuery.of(context).size.width * 0.82,
        child: SafeArea(
          child: MobileFolderBrowser(
            rootPath: _sidebarFolderPath,
            selectedPath: _currentFilePath,
            onFileSelected: (path) {
              // Close the drawer, then load the file
              Navigator.of(context).pop();
              _loadFilePath(path);
            },
            onFolderOpened: (folderPath) {
              setState(() => _sidebarFolderPath = folderPath);
            },
          ),
        ),
      ),

      // ── Editor / Preview body ─────────────────────────────────────────
      body: _content.isEmpty && !hasFile
          ? _buildFolderOpenedPlaceholder()
          : EditorSplitView(
              key: ValueKey(_fileLoadCount),
              initialContent: _content,
              onChanged: (newContent) => _content = newContent,
              searchController: _search,
            ),
    );
  }

  /// Shown when a folder was opened but no file has been selected yet.
  Widget _buildFolderOpenedPlaceholder() {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.folder_open_outlined,
              size: 72,
              color: colorScheme.onSurfaceVariant.withAlpha(100),
            ),
            const SizedBox(height: 20),
            Text(
              _sidebarFolderPath != null
                  ? p.basename(_sidebarFolderPath!)
                  : 'Folder opened',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tap the \u2630 menu icon to browse and open a file.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              icon: const Icon(Icons.menu_rounded),
              label: const Text('Browse Files'),
            ),
          ],
        ),
      ),
    );
  }
}
