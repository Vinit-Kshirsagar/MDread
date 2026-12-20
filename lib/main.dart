import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:macos_ui/macos_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mdread/core/document_text_scale.dart';
import 'package:mdread/core/recent_files.dart';
import 'package:mdread/drop/drop_shell.dart';
import 'package:mdread/editor/editor_split_view.dart';
import 'package:mdread/macos/macos_shell.dart';
import 'package:mdread/mobile/home_screen.dart';
import 'package:mdread/sidebar/file_sidebar.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb && Platform.isMacOS) {
    await const MacosWindowUtilsConfig().apply();
    await WindowManipulator.setWindowMinSize(const Size(860, 560));
  }
  final prefs = await SharedPreferences.getInstance();
  final isDark = prefs.getBool('darkMode') ?? false;
  final storedScale = prefs.getInt('textScalePercent') ?? 100;
  final textPercent = textScaleSteps.contains(storedScale) ? storedScale : 100;
  runApp(MDreadApp(initialDarkMode: isDark, initialTextPercent: textPercent));
}

// ── Platform helpers ───────────────────────────────────────────────────────

/// True when the app is running on a mobile platform (Android or iOS).
bool get _isMobile => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

/// True when the app is running on a desktop platform (macOS/Windows/Linux).
bool get _isDesktop =>
    !kIsWeb && (Platform.isMacOS || Platform.isWindows || Platform.isLinux);

/// Native macOS chrome. Uses [defaultTargetPlatform] so widget tests, which
/// report Android, keep the Material shell.
bool get _isMacosApp =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;

// ── Root app – holds ThemeMode state ──────────────────────────────────────

class MDreadApp extends StatefulWidget {
  final bool initialDarkMode;
  final int initialTextPercent;
  const MDreadApp({
    super.key,
    required this.initialDarkMode,
    this.initialTextPercent = 100,
  });

  @override
  State<MDreadApp> createState() => _MDreadAppState();
}

class _MDreadAppState extends State<MDreadApp> {
  late ThemeMode _themeMode;
  late int _textPercent;

  // Intent channel for Android — receives files opened from other apps
  static const _intentChannel = MethodChannel('com.example.mdread/intent');

  /// Content pushed in from an external intent (Android VIEW action).
  String? _sharedContent;
  String? _sharedName;

  /// Key used to reach MobileHomeScreen's state for late intent deliveries.
  final GlobalKey<MobileHomeScreenState> _homeScreenKey = GlobalKey();

  /// Key used to reach _AppShellState for late file-open deliveries (macOS).
  final GlobalKey<_AppShellState> _shellKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _themeMode = widget.initialDarkMode ? ThemeMode.dark : ThemeMode.light;
    _textPercent = widget.initialTextPercent;
    if (_isMobile) {
      _setupIntentChannel();
    }
    if (!kIsWeb && Platform.isMacOS) {
      _setupMacosFilePolling();
    }
  }

  /// macOS cold-launch file info read from the temp JSON file Swift wrote.
  Map<String, String>? _macosInitialFileInfo;
  Timer? _macosFilePollTimer;

  void _setupMacosFilePolling() {
    _checkTempFile();
    _macosFilePollTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _checkTempFile();
    });
  }

  Future<void> _checkTempFile() async {
    try {
      final dir = await getTemporaryDirectory();
      final tempFile = File('${dir.path}/mdread_pending.json');
      if (!tempFile.existsSync()) return;

      final raw = jsonDecode(tempFile.readAsStringSync()) as Map;
      final info = Map<String, String>.from(raw);

      // Delete the file so we don't process it again
      tempFile.deleteSync();

      if (!mounted) return;
      if (_shellKey.currentState != null) {
        _shellKey.currentState!.loadFileInfo(info['path']!, info['content']!);
      } else {
        setState(() => _macosInitialFileInfo = info);
      }
    } catch (e) {
      debugPrint('Error reading pending file: $e');
    }
  }

  @override
  void dispose() {
    _macosFilePollTimer?.cancel();
    super.dispose();
  }

  void _setupIntentChannel() {
    _intentChannel.setMethodCallHandler((call) async {
      if (call.method == 'onNewFile') {
        final content = call.arguments as String?;
        if (content != null) _onSharedFile(content, 'shared_file.md');
      }
    });
    _intentChannel.invokeMethod<String>('getInitialFile').then((content) {
      if (content != null) {
        if (mounted) {
          setState(() {
            _sharedContent = content;
            _sharedName = 'shared_file.md';
          });
        }
      }
    });
  }

  void _onSharedFile(String content, String name) {
    // If the home screen is already mounted, push the reader from there
    final homeState = _homeScreenKey.currentState;
    if (homeState != null && homeState.mounted) {
      homeState.openSharedContent(content, name);
    } else {
      // App is still starting — store it so the home screen picks it up
      if (mounted) {
        setState(() {
          _sharedContent = content;
          _sharedName = name;
        });
      }
    }
  }

  Future<void> _toggleTheme() async {
    final newMode = _themeMode == ThemeMode.light
        ? ThemeMode.dark
        : ThemeMode.light;
    setState(() => _themeMode = newMode);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('darkMode', newMode == ThemeMode.dark);
  }

  Future<void> _setTextPercent(int percent) async {
    if (!_textPercentInRange(percent) || percent == _textPercent) return;
    setState(() => _textPercent = percent);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('textScalePercent', percent);
  }

  void _increaseTextSize() {
    for (final step in textScaleSteps) {
      if (step > _textPercent) {
        _setTextPercent(step);
        return;
      }
    }
  }

  void _decreaseTextSize() {
    for (final step in textScaleSteps.reversed) {
      if (step < _textPercent) {
        _setTextPercent(step);
        return;
      }
    }
  }

  void _resetTextSize() => _setTextPercent(100);

  bool _textPercentInRange(int percent) => textScaleSteps.contains(percent);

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
      builder: (context, child) {
        final scaled = DocumentTextScale(
          percent: _textPercent,
          increase: _increaseTextSize,
          decrease: _decreaseTextSize,
          reset: _resetTextSize,
          select: _setTextPercent,
          child: Shortcuts(
            shortcuts: textScaleShortcuts,
            child: Actions(
              actions: <Type, Action<Intent>>{
                IncreaseTextSizeIntent: CallbackAction<IncreaseTextSizeIntent>(
                  onInvoke: (_) {
                    _increaseTextSize();
                    return null;
                  },
                ),
                DecreaseTextSizeIntent: CallbackAction<DecreaseTextSizeIntent>(
                  onInvoke: (_) {
                    _decreaseTextSize();
                    return null;
                  },
                ),
                ResetTextSizeIntent: CallbackAction<ResetTextSizeIntent>(
                  onInvoke: (_) {
                    _resetTextSize();
                    return null;
                  },
                ),
              },
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        );
        if (!_isMacosApp) return scaled;
        final macosTheme = _themeMode == ThemeMode.dark
            ? MacosThemeData.dark()
            : MacosThemeData.light();
        return MacosTheme(
          data: macosTheme,
          child: Material(type: MaterialType.transparency, child: scaled),
        );
      },
      home: _isMobile
          ? MobileHomeScreen(
              key: _homeScreenKey,
              themeMode: _themeMode,
              onToggleTheme: _toggleTheme,
              initialSharedContent: _sharedContent,
              initialSharedName: _sharedName,
            )
          : _AppShell(
              key: _shellKey,
              themeMode: _themeMode,
              onToggleTheme: _toggleTheme,
              initialFileInfo: _macosInitialFileInfo,
            ),
    );
  }
}

// ── Shell widget ──────────────────────────────────────────────────────────

class _AppShell extends StatefulWidget {
  final ThemeMode themeMode;
  final VoidCallback onToggleTheme;

  /// Pre-read file from macOS: {"path": ..., "content": ...}
  final Map<String, String>? initialFileInfo;

  const _AppShell({
    super.key,
    required this.themeMode,
    required this.onToggleTheme,
    this.initialFileInfo,
  });

  @override
  State<_AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<_AppShell> {
  /// Absolute file path of the currently open file.
  String? _currentFilePath;
  String? _currentFileName;
  String _content = _sampleMarkdown;

  @override
  void dispose() {
    _noticeTimer?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadRecents();
    final info = widget.initialFileInfo;
    if (info != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        loadFileInfo(info['path']!, info['content']!);
      });
    }
  }

  /// Incremented each time a file is loaded. Used as a Key on EditorSplitView
  /// to force Flutter to fully recreate the editor (and its CodeController)
  /// rather than relying on didUpdateWidget comparison chains.
  int _fileLoadCount = 0;

  Timer? _noticeTimer;
  String? _notice;

  /// Currently open sidebar folder path.
  String? _sidebarRootPath;

  List<RecentFile> _recentFiles = [];

  /// Whether the sidebar panel is visible.
  bool _sidebarVisible = true;

  // ── File operations ────────────────────────────────────────────────────

  Future<void> _openFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['md', 'markdown', 'txt'],
        allowMultiple: false,
        // Always request bytes — avoids path-based read issues on macOS
        // (sandboxing) and Android (scoped storage).
        withData: true,
      );

      if (result == null || result.files.isEmpty) return;
      final picked = result.files.first;

      String content;
      if (picked.bytes != null && picked.bytes!.isNotEmpty) {
        content = utf8.decode(picked.bytes!, allowMalformed: true);
      } else if (picked.path != null) {
        // Fallback to path-based reading if bytes weren't provided.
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
        // Auto-set sidebar root to the file's parent directory (desktop only).
        if (_isDesktop && picked.path != null) {
          _sidebarRootPath ??= p.dirname(picked.path!);
        }
      });
      if (picked.path != null) _rememberRecent(picked.path!);
    } catch (e) {
      _showSnack('Failed to open file: $e');
    }
  }

  /// Load a file by absolute path (used by the sidebar on desktop).
  Future<void> _loadFilePath(String filePath) async {
    if (!File(filePath).existsSync()) {
      _rememberRecentRemoval(filePath);
      _showSnack('File no longer exists');
      return;
    }
    try {
      final content = await File(filePath).readAsString();
      if (!mounted) return;
      setState(() {
        _currentFilePath = filePath;
        _currentFileName = p.basename(filePath);
        _content = content;
        _fileLoadCount++;
        // Keep an already open folder. Only adopt the parent when none is open.
        if (_isDesktop) {
          _sidebarRootPath ??= p.dirname(filePath);
        }
      });
      _rememberRecent(filePath);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _currentFilePath = filePath;
        _currentFileName = p.basename(filePath);
        _content =
            '# Error loading file\n\n```text\n$e\n```\n\nPath: `$filePath`';
        _fileLoadCount++;
      });
      _showSnack('Failed to open file: $e');
    }
  }

  /// Called by the macOS channel when the content has already been read by
  /// Swift (bypasses Dart File I/O, which can fail due to sandboxing).
  void loadFileInfo(String filePath, String content) {
    if (!mounted) return;
    setState(() {
      _currentFilePath = filePath;
      _currentFileName = p.basename(filePath);
      _content = content;
      _fileLoadCount++;
      if (_isDesktop) {
        _sidebarRootPath ??= p.dirname(filePath);
      }
    });
    _rememberRecent(filePath);
  }

  /// Create a new blank Markdown file.
  /// On desktop: shows a save dialog to pick the location.
  /// On mobile: opens an empty editor (saved later via share/export).
  Future<void> _newFile() async {
    if (_isDesktop) {
      final savePath = await FilePicker.platform.saveFile(
        dialogTitle: 'Create New Markdown File',
        fileName: 'untitled.md',
        type: FileType.custom,
        allowedExtensions: ['md', 'markdown'],
      );
      if (savePath == null) return;
      // Write an empty file to disk.
      final file = File(savePath);
      await file.writeAsString('');
      if (!mounted) return;
      setState(() {
        _currentFilePath = savePath;
        _currentFileName = p.basename(savePath);
        _content = '';
        _fileLoadCount++;
        _sidebarRootPath ??= p.dirname(savePath);
      });
      _rememberRecent(savePath);
      _showSnack('Created ${p.basename(savePath)}');
    } else {
      // Mobile: just clear the editor for a fresh document.
      if (!mounted) return;
      setState(() {
        _currentFilePath = null;
        _currentFileName = null;
        _content = '';
        _fileLoadCount++;
      });
    }
  }

  Future<void> _saveFile() async {
    if (_isMobile) {
      await _shareFileMobile();
    } else {
      await _saveFileDesktop();
    }
  }

  /// Desktop: write directly to the current file path, or prompt for a path.
  Future<void> _saveFileDesktop() async {
    if (_currentFilePath != null) {
      try {
        await File(_currentFilePath!).writeAsString(_content);
        _showSnack('File saved');
      } catch (e) {
        _showSnack('Failed to save: $e');
      }
    } else {
      await _saveFileAs();
    }
  }

  /// Mobile: dump to a temp file and open the native share/export sheet.
  Future<void> _shareFileMobile() async {
    try {
      final dir = await getTemporaryDirectory();
      final fileName = _currentFileName ?? 'document.md';
      final tempFile = File('${dir.path}/$fileName');
      await tempFile.writeAsString(_content);
      await Share.shareXFiles([
        XFile(tempFile.path, mimeType: 'text/markdown'),
      ], subject: fileName);
    } catch (e) {
      _showSnack('Failed to export: $e');
    }
  }

  Future<void> _saveFileAs() async {
    if (_isMobile) {
      // On mobile "Save As" == share sheet
      await _shareFileMobile();
      return;
    }

    // Desktop: system save dialog
    final savePath = await FilePicker.platform.saveFile(
      dialogTitle: 'Save Markdown File',
      fileName: _currentFileName ?? 'untitled.md',
      type: FileType.custom,
      allowedExtensions: ['md', 'markdown'],
    );

    if (savePath != null) {
      final bytes = Uint8List.fromList(_content.codeUnits);
      await File(savePath).writeAsBytes(bytes);
      if (!mounted) return;
      setState(() {
        _currentFilePath = savePath;
        _currentFileName = p.basename(savePath);
      });
      _showSnack('File saved');
    }
  }

  Future<void> _loadRecents() async {
    final files = await RecentFilesStore.load();
    if (!mounted) return;
    setState(() => _recentFiles = files);
  }

  Future<void> _rememberRecent(String path) async {
    final files = await RecentFilesStore.touch(path);
    if (!mounted) return;
    setState(() => _recentFiles = files);
  }

  Future<void> _rememberRecentRemoval(String path) async {
    final files = await RecentFilesStore.remove(path);
    if (!mounted) return;
    setState(() => _recentFiles = files);
  }

  Future<void> _openFolder() async {
    final dirPath = await FilePicker.platform.getDirectoryPath(
      dialogTitle: 'Open Folder',
    );
    if (dirPath != null && mounted) {
      setState(() => _sidebarRootPath = dirPath);
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    if (_isMacosApp) {
      _noticeTimer?.cancel();
      setState(() => _notice = message);
      _noticeTimer = Timer(const Duration(seconds: 2), () {
        if (mounted) setState(() => _notice = null);
      });
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // ── Build ──────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_isMacosApp) {
      return MacosDocumentShell(
        themeMode: widget.themeMode,
        onToggleTheme: widget.onToggleTheme,
        fileName: _currentFileName,
        filePath: _currentFilePath,
        content: _content,
        fileLoadCount: _fileLoadCount,
        rootPath: _sidebarRootPath,
        onContentChanged: (newContent) => _content = newContent,
        onFileSelected: _loadFilePath,
        onFolderOpened: (folderPath) {
          setState(() => _sidebarRootPath = folderPath);
        },
        onFileDropped: _loadFilePath,
        onNewFile: _newFile,
        onOpenFile: _openFile,
        onOpenFolder: _openFolder,
        recentFiles: _recentFiles,
        onSave: _saveFile,
        onSaveAs: _saveFileAs,
        onStatus: _showSnack,
        notice: _notice,
      );
    }

    final isDark = widget.themeMode == ThemeMode.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _currentFileName != null ? 'MDread — $_currentFileName' : 'MDread',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        actions: [
          // Sidebar toggle — desktop only
          if (_isDesktop)
            IconButton(
              icon: const Icon(Icons.account_tree_outlined),
              tooltip: _sidebarVisible ? 'Hide Sidebar' : 'Show Sidebar',
              onPressed: () =>
                  setState(() => _sidebarVisible = !_sidebarVisible),
            ),
          // New file
          IconButton(
            icon: const Icon(Icons.add_outlined),
            tooltip: 'New File',
            onPressed: _newFile,
          ),
          // Open file
          IconButton(
            icon: const Icon(Icons.folder_open_outlined),
            tooltip: 'Open File',
            onPressed: _openFile,
          ),
          // Save / Export
          IconButton(
            icon: Icon(_isMobile ? Icons.share_outlined : Icons.save_outlined),
            tooltip: _isMobile ? 'Export / Share' : 'Save (⌘S)',
            onPressed: _saveFile,
          ),
          // Save As — desktop only (mobile reuses share)
          if (_isDesktop)
            IconButton(
              icon: const Icon(Icons.save_as_outlined),
              tooltip: 'Save As',
              onPressed: _saveFileAs,
            ),
          // Theme toggle
          IconButton(
            icon: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            ),
            tooltip: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
            onPressed: widget.onToggleTheme,
          ),
        ],
      ),
      body: _isDesktop ? _buildDesktopBody() : _buildMobileBody(),
    );
  }

  // ── Desktop layout ─────────────────────────────────────────────────────

  Widget _buildDesktopBody() {
    return DropShell(
      onFileDropped: _loadFilePath,
      child: Row(
        children: [
          // Sidebar (animated show/hide)
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOutCubic,
            alignment: Alignment.centerLeft,
            child: _sidebarVisible
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FileSidebar(
                        rootPath: _sidebarRootPath,
                        selectedPath: _currentFilePath,
                        onFileSelected: _loadFilePath,
                        onFolderOpened: (folderPath) {
                          setState(() => _sidebarRootPath = folderPath);
                        },
                      ),
                      const VerticalDivider(width: 1),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
          Expanded(
            child: EditorSplitView(
              key: ValueKey(_fileLoadCount),
              initialContent: _content,
              onChanged: (newContent) => _content = newContent,
            ),
          ),
        ],
      ),
    );
  }

  // ── Mobile layout ──────────────────────────────────────────────────────

  /// On mobile there is no sidebar and no drag-drop.
  /// The EditorSplitView handles the narrow-screen tab layout (Edit / Preview)
  /// automatically via its LayoutBuilder breakpoint.
  Widget _buildMobileBody() {
    return EditorSplitView(
      key: ValueKey(_fileLoadCount),
      initialContent: _content,
      onChanged: (newContent) => _content = newContent,
    );
  }
}

// ── Sample content ─────────────────────────────────────────────────────────

const _sampleMarkdown = '''
# Welcome to MDread

A GitHub-style Markdown editor and previewer for **macOS** and **Android**.

## Features

- **Bold**, *italic*, ~~strikethrough~~
- [Links](https://flutter.dev) and `inline code`
- Tables, task lists, footnotes, syntax-highlighted code blocks

### Task List
- [x] Phase 0 — Project setup
- [x] Phase 1 — Core markdown rendering
- [x] Phase 2 — Editor + Split view
- [x] Phase 3 — macOS native integration
- [x] Phase 4 — Android support

### Code

```dart
void main() {
  print('Hello MDread!');
}
```

### Table

| Feature       | Status         |
| ------------- | -------------- |
| Preview       | ✅ Done        |
| Editor        | ✅ Done        |
| macOS         | ✅ Done        |
| Android       | ✅ Done        |

### Footnotes

Markdown is great.[^1]

[^1]: And so is Flutter.
''';
