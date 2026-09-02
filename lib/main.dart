import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:file_selector/file_selector.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:path/path.dart' as p;
import 'package:mdread/editor/editor_split_view.dart';
import 'package:mdread/sidebar/file_sidebar.dart';

void main() {
  runApp(const MDreadApp());
}

// ── Root app – holds ThemeMode state ──────────────────────────────────────

class MDreadApp extends StatefulWidget {
  const MDreadApp({super.key});

  @override
  State<MDreadApp> createState() => _MDreadAppState();
}

class _MDreadAppState extends State<MDreadApp> {
  ThemeMode _themeMode = ThemeMode.light;

  void _toggleTheme() {
    setState(() {
      _themeMode =
          _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MDread',
      themeMode: _themeMode,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blueGrey),
        useMaterial3: true,
      ),
      darkTheme: ThemeData.dark(useMaterial3: true).copyWith(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blueGrey,
          brightness: Brightness.dark,
        ),
      ),
      home: _AppShell(
        themeMode: _themeMode,
        onToggleTheme: _toggleTheme,
      ),
    );
  }
}

// ── Shell widget ──────────────────────────────────────────────────────────

class _AppShell extends StatefulWidget {
  final ThemeMode themeMode;
  final VoidCallback onToggleTheme;

  const _AppShell({
    required this.themeMode,
    required this.onToggleTheme,
  });

  @override
  State<_AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<_AppShell> {
  XFile? _currentFile;
  String _content = _sampleMarkdown;
  bool _isDragging = false;

  /// Currently open sidebar folder path.
  String? _sidebarRootPath;

  /// Whether the sidebar panel is visible.
  bool _sidebarVisible = true;

  // ── File operations ────────────────────────────────────────────────────

  Future<void> _openFile() async {
    const XTypeGroup typeGroup = XTypeGroup(
      label: 'Markdown',
      extensions: <String>['md', 'markdown'],
    );
    final XFile? file =
        await openFile(acceptedTypeGroups: <XTypeGroup>[typeGroup]);
    if (file != null) {
      await _loadFile(file);
    }
  }

  Future<void> _loadFile(XFile file) async {
    final content = await file.readAsString();
    if (!mounted) return;
    setState(() {
      _currentFile = file;
      _content = content;
      // Auto-set sidebar root to the file's parent directory if not already set.
      _sidebarRootPath ??= p.dirname(file.path);
    });
  }

  Future<void> _loadFilePath(String filePath) async {
    final file = XFile(filePath);
    await _loadFile(file);
  }

  Future<void> _saveFile() async {
    if (_currentFile == null) {
      await _saveFileAs();
      return;
    }

    // For desktop:
    try {
      final file = File(_currentFile!.path);
      await file.writeAsString(_content);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('File saved successfully')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save file: $e')),
        );
      }
    }
  }

  Future<void> _saveFileAs() async {
    const XTypeGroup typeGroup = XTypeGroup(
      label: 'Markdown',
      extensions: <String>['md'],
    );
    final FileSaveLocation? result = await getSaveLocation(
      suggestedName: _currentFile?.name ?? 'untitled.md',
      acceptedTypeGroups: <XTypeGroup>[typeGroup],
    );
    if (result != null) {
      final Uint8List fileData = Uint8List.fromList(_content.codeUnits);
      final XFile textFile =
          XFile.fromData(fileData, mimeType: 'text/markdown');
      await textFile.saveTo(result.path);
      if (!mounted) return;
      setState(() {
        _currentFile = XFile(result.path);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('File saved successfully')),
      );
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark = widget.themeMode == ThemeMode.dark;

    return DropTarget(
      onDragDone: (detail) async {
        if (detail.files.isNotEmpty) {
          final file = detail.files.first;
          if (file.name.endsWith('.md') || file.name.endsWith('.markdown')) {
            await _loadFile(file);
          }
        }
      },
      onDragEntered: (detail) {
        setState(() => _isDragging = true);
      },
      onDragExited: (detail) {
        setState(() => _isDragging = false);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _currentFile != null
                ? 'MDread — ${_currentFile!.name}'
                : 'MDread',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          actions: [
            // Sidebar toggle
            IconButton(
              icon: const Icon(Icons.account_tree_outlined),
              tooltip: _sidebarVisible ? 'Hide Sidebar' : 'Show Sidebar',
              onPressed: () {
                setState(() => _sidebarVisible = !_sidebarVisible);
              },
            ),
            // Open file
            IconButton(
              icon: const Icon(Icons.folder_open_outlined),
              tooltip: 'Open File',
              onPressed: _openFile,
            ),
            // Save
            IconButton(
              icon: const Icon(Icons.save_outlined),
              tooltip: 'Save (⌘S)',
              onPressed: _saveFile,
            ),
            // Save As
            IconButton(
              icon: const Icon(Icons.save_as_outlined),
              tooltip: 'Save As',
              onPressed: _saveFileAs,
            ),
            // Theme toggle
            IconButton(
              icon: Icon(
                isDark
                    ? Icons.light_mode_outlined
                    : Icons.dark_mode_outlined,
              ),
              tooltip: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
              onPressed: widget.onToggleTheme,
            ),
          ],
        ),
        body: Container(
          decoration: BoxDecoration(
            border: Border.all(
              color: _isDragging
                  ? Theme.of(context).colorScheme.primary
                  : Colors.transparent,
              width: _isDragging ? 4.0 : 0.0,
            ),
          ),
          child: Row(
            children: [
              // ── Sidebar ───────────────────────────────────────────────
              if (_sidebarVisible) ...[
                FileSidebar(
                  rootPath: _sidebarRootPath,
                  selectedPath: _currentFile?.path,
                  onFileSelected: _loadFilePath,
                  onFolderOpened: (folderPath) {
                    setState(() => _sidebarRootPath = folderPath);
                  },
                ),
                const VerticalDivider(width: 1),
              ],

              // ── Main editor/preview split ─────────────────────────────
              Expanded(
                child: EditorSplitView(
                  initialContent: _content,
                  onChanged: (newContent) {
                    _content = newContent;
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const _sampleMarkdown = '''
# Welcome to MDread

A GitHub-style Markdown editor and previewer.

## Features

- **Bold**, *italic*, ~~strikethrough~~
- [Links](https://flutter.dev) and `inline code`
- Tables, task lists, footnotes, syntax-highlighted code blocks

### Task List
- [x] Phase 0 — Project setup
- [x] Phase 1 — Core markdown rendering
- [ ] Phase 2 — Editor + Split view
- [ ] Phase 3 — macOS native integration

### Code

```dart
void main() {
  print('Hello MDread!');
}
```

### Table

| Feature | Status |
| ------- | ------ |
| Preview | ✅ Done |
| Editor  | 🔨 In progress |

### Footnotes

Markdown is great.[^1]

[^1]: And so is Flutter.
''';
