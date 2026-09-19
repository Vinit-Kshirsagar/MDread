import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'reader_screen.dart';

// ── Model ─────────────────────────────────────────────────────────────────

class _RecentFile {
  final String path;
  final String name;
  final String folder;
  final DateTime accessedAt;

  _RecentFile({
    required this.path,
    required this.name,
    required this.folder,
    required this.accessedAt,
  });

  Map<String, dynamic> toJson() => {
        'path': path,
        'name': name,
        'folder': folder,
        'accessedAt': accessedAt.toIso8601String(),
      };

  factory _RecentFile.fromJson(Map<String, dynamic> json) => _RecentFile(
        path: json['path'] as String,
        name: json['name'] as String,
        folder: json['folder'] as String,
        accessedAt: DateTime.parse(json['accessedAt'] as String),
      );
}

// ── Home Screen ───────────────────────────────────────────────────────────

class MobileHomeScreen extends StatefulWidget {
  final ThemeMode themeMode;
  final VoidCallback onToggleTheme;

  /// If the app was launched by opening a file externally, this content is
  /// provided and we navigate directly to the reader.
  final String? initialSharedContent;
  final String? initialSharedName;

  const MobileHomeScreen({
    super.key,
    required this.themeMode,
    required this.onToggleTheme,
    this.initialSharedContent,
    this.initialSharedName,
  });

  @override
  State<MobileHomeScreen> createState() => MobileHomeScreenState();
}

class MobileHomeScreenState extends State<MobileHomeScreen>
    with SingleTickerProviderStateMixin {
  List<_RecentFile> _recentFiles = [];
  List<String> _recentFolders = [];
  late AnimationController _animController;
  late Animation<double> _fadeAnim;
  bool _loading = true;

  static const _prefsKeyFiles = 'recent_files_v2';
  static const _prefsKeyFolders = 'recent_folders_v2';
  static const _maxRecentFiles = 10;
  static const _maxRecentFolders = 5;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fadeAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOut,
    );
    _loadRecents().then((_) {
      if (mounted) {
        setState(() => _loading = false);
        _animController.forward();
        // If launched from an external file intent
        if (widget.initialSharedContent != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            openSharedContent(
              widget.initialSharedContent!,
              widget.initialSharedName ?? 'shared_file.md',
            );
          });
        }
      }
    });
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  // ── Persistence ──────────────────────────────────────────────────────────

  Future<void> _loadRecents() async {
    final prefs = await SharedPreferences.getInstance();
    final filesJson = prefs.getStringList(_prefsKeyFiles) ?? [];
    final foldersRaw = prefs.getStringList(_prefsKeyFolders) ?? [];

    final files = <_RecentFile>[];
    for (final s in filesJson) {
      try {
        files.add(_RecentFile.fromJson(
            jsonDecode(s) as Map<String, dynamic>));
      } catch (_) {}
    }

    // Filter out files that no longer exist
    final existingFiles = files.where((f) => File(f.path).existsSync()).toList();

    setState(() {
      _recentFiles = existingFiles;
      _recentFolders =
          foldersRaw.where((f) => Directory(f).existsSync()).toList();
    });
  }

  Future<void> _saveRecents() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _prefsKeyFiles,
      _recentFiles.map((f) => jsonEncode(f.toJson())).toList(),
    );
    await prefs.setStringList(_prefsKeyFolders, _recentFolders);
  }

  void _addRecentFile(String filePath) {
    final name = p.basename(filePath);
    final folder = p.dirname(filePath);
    _recentFiles.removeWhere((f) => f.path == filePath);
    _recentFiles.insert(
      0,
      _RecentFile(
        path: filePath,
        name: name,
        folder: folder,
        accessedAt: DateTime.now(),
      ),
    );
    if (_recentFiles.length > _maxRecentFiles) {
      _recentFiles = _recentFiles.sublist(0, _maxRecentFiles);
    }
    _saveRecents();
  }

  void _addRecentFolder(String folderPath) {
    _recentFolders.remove(folderPath);
    _recentFolders.insert(0, folderPath);
    if (_recentFolders.length > _maxRecentFolders) {
      _recentFolders = _recentFolders.sublist(0, _maxRecentFolders);
    }
    _saveRecents();
  }

  void _removeRecentFile(String filePath) {
    setState(() => _recentFiles.removeWhere((f) => f.path == filePath));
    _saveRecents();
  }

  // ── Navigation ───────────────────────────────────────────────────────────

  void openSharedContent(String content, String name) {
    Navigator.push(
      context,
      _slideRoute(
        MobileReaderScreen(
          content: content,
          fileName: name,
          filePath: null,
          themeMode: widget.themeMode,
          onToggleTheme: widget.onToggleTheme,
        ),
      ),
    );
  }

  Future<void> _openFilePicker() async {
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
        content = const Utf8Decoder(allowMalformed: true).convert(picked.bytes!);
      } else if (picked.path != null) {
        content = await File(picked.path!).readAsString();
      } else {
        _showSnack('Could not read file');
        return;
      }

      if (!mounted) return;
      if (picked.path != null) _addRecentFile(picked.path!);

      Navigator.push(
        context,
        _slideRoute(
          MobileReaderScreen(
            content: content,
            fileName: picked.name,
            filePath: picked.path,
            themeMode: widget.themeMode,
            onToggleTheme: widget.onToggleTheme,
            onFileSaved: (path) {
              if (path != null) _addRecentFile(path);
            },
          ),
        ),
      );
    } catch (e) {
      _showSnack('Failed to open file: $e');
    }
  }

  Future<void> _openFolderPicker() async {
    final dirPath = await FilePicker.platform.getDirectoryPath(
      dialogTitle: 'Open Folder',
    );
    if (dirPath == null || !mounted) return;
    _addRecentFolder(dirPath);
    setState(() {});

    Navigator.push(
      context,
      _slideRoute(
        MobileReaderScreen(
          content: '',
          fileName: null,
          filePath: null,
          initialFolderPath: dirPath,
          themeMode: widget.themeMode,
          onToggleTheme: widget.onToggleTheme,
          onFileSaved: (path) {
            if (path != null) _addRecentFile(path);
          },
        ),
      ),
    );
  }

  Future<void> _openRecentFile(_RecentFile recent) async {
    if (!File(recent.path).existsSync()) {
      setState(() => _recentFiles.removeWhere((f) => f.path == recent.path));
      _saveRecents();
      _showSnack('File no longer exists');
      return;
    }
    try {
      final content = await File(recent.path).readAsString();
      if (!mounted) return;
      _addRecentFile(recent.path);
      setState(() {});

      Navigator.push(
        context,
        _slideRoute(
          MobileReaderScreen(
            content: content,
            fileName: recent.name,
            filePath: recent.path,
            themeMode: widget.themeMode,
            onToggleTheme: widget.onToggleTheme,
            onFileSaved: (path) {
              if (path != null) _addRecentFile(path);
            },
          ),
        ),
      );
    } catch (e) {
      _showSnack('Failed to open: $e');
    }
  }

  Future<void> _openRecentFolder(String folderPath) async {
    if (!Directory(folderPath).existsSync()) {
      setState(() => _recentFolders.remove(folderPath));
      _saveRecents();
      _showSnack('Folder no longer exists');
      return;
    }
    _addRecentFolder(folderPath);
    if (!mounted) return;
    setState(() {});

    Navigator.push(
      context,
      _slideRoute(
        MobileReaderScreen(
          content: '',
          fileName: null,
          filePath: null,
          initialFolderPath: folderPath,
          themeMode: widget.themeMode,
          onToggleTheme: widget.onToggleTheme,
          onFileSaved: (path) {
            if (path != null) _addRecentFile(path);
          },
        ),
      ),
    );
  }

  PageRoute<void> _slideRoute(Widget page) {
    return PageRouteBuilder(
      pageBuilder: (_, animation, _) => page,
      transitionsBuilder: (_, animation, _, child) {
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(1.0, 0.0),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
          child: child,
        );
      },
      transitionDuration: const Duration(milliseconds: 300),
    );
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark = widget.themeMode == ThemeMode.dark;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'MDread',
          style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.5),
        ),
        centerTitle: false,
        actions: [
          IconButton(
            icon: Icon(isDark
                ? Icons.light_mode_outlined
                : Icons.dark_mode_outlined),
            tooltip: isDark ? 'Light Mode' : 'Dark Mode',
            onPressed: widget.onToggleTheme,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : FadeTransition(
              opacity: _fadeAnim,
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                slivers: [
                  // ── Hero section ─────────────────────────────────────
                  SliverToBoxAdapter(
                    child: _buildHero(colorScheme),
                  ),

                  // ── Open actions ─────────────────────────────────────
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    sliver: SliverToBoxAdapter(
                      child: _buildActions(),
                    ),
                  ),

                  // ── Recent Files ─────────────────────────────────────
                  if (_recentFiles.isNotEmpty) ...[
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                      sliver: SliverToBoxAdapter(
                        child: _SectionHeader(
                          icon: Icons.history_rounded,
                          title: 'Recent Files',
                          onClear: () {
                            setState(() => _recentFiles.clear());
                            _saveRecents();
                          },
                        ),
                      ),
                    ),
                    SliverList.separated(
                      itemCount: _recentFiles.length,
                      separatorBuilder: (_, _) =>
                          const Divider(height: 1, indent: 64),
                      itemBuilder: (context, i) {
                        final file = _recentFiles[i];
                        return _RecentFileTile(
                          file: file,
                          onTap: () => _openRecentFile(file),
                          onRemove: () {
                            setState(() =>
                                _removeRecentFile(file.path));
                          },
                        );
                      },
                    ),
                  ],

                  // ── Recent Folders ───────────────────────────────────
                  if (_recentFolders.isNotEmpty) ...[
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
                      sliver: SliverToBoxAdapter(
                        child: _SectionHeader(
                          icon: Icons.folder_outlined,
                          title: 'Recent Folders',
                          onClear: () {
                            setState(() => _recentFolders.clear());
                            _saveRecents();
                          },
                        ),
                      ),
                    ),
                    SliverList.separated(
                      itemCount: _recentFolders.length,
                      separatorBuilder: (_, _) =>
                          const Divider(height: 1, indent: 64),
                      itemBuilder: (context, i) {
                        final folder = _recentFolders[i];
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor:
                                colorScheme.tertiaryContainer,
                            child: Icon(Icons.folder_rounded,
                                color:
                                    colorScheme.onTertiaryContainer,
                                size: 22),
                          ),
                          title: Text(
                            p.basename(folder),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.w500),
                          ),
                          subtitle: Text(
                            folder,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: const Icon(
                              Icons.chevron_right_rounded),
                          onTap: () => _openRecentFolder(folder),
                          onLongPress: () {
                            setState(() =>
                                _recentFolders.remove(folder));
                            _saveRecents();
                          },
                        );
                      },
                    ),
                  ],

                  // ── Empty state ──────────────────────────────────────
                  if (_recentFiles.isEmpty && _recentFolders.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _buildEmptyState(colorScheme),
                    ),

                  // Bottom padding
                  const SliverPadding(
                      padding: EdgeInsets.only(bottom: 40)),
                ],
              ),
            ),
    );
  }

  Widget _buildHero(ColorScheme colorScheme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colorScheme.primaryContainer,
            colorScheme.secondaryContainer,
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: colorScheme.primary,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.article_rounded,
                    color: colorScheme.onPrimary, size: 30),
              ),
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'MDread',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: colorScheme.onPrimaryContainer,
                      letterSpacing: -0.5,
                    ),
                  ),
                  Text(
                    'Markdown reader & editor',
                    style: TextStyle(
                      fontSize: 13,
                      color: colorScheme.onPrimaryContainer.withAlpha(180),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActions() {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Row(
        children: [
          Expanded(
            child: _ActionCard(
              icon: Icons.insert_drive_file_outlined,
              label: 'Open File',
              subtitle: '.md / .markdown',
              onTap: _openFilePicker,
              primary: true,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _ActionCard(
              icon: Icons.folder_open_outlined,
              label: 'Open Folder',
              subtitle: 'Browse directory',
              onTap: _openFolderPicker,
              primary: false,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(ColorScheme colorScheme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.auto_stories_outlined,
              size: 80,
              color: colorScheme.onSurfaceVariant.withAlpha(80),
            ),
            const SizedBox(height: 20),
            Text(
              'No recent files',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Open a file or folder to get started.\nYour recent files will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colorScheme.onSurfaceVariant.withAlpha(180),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Supporting Widgets ────────────────────────────────────────────────────

class _ActionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;
  final bool primary;

  const _ActionCard({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
    required this.primary,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final bgColor =
        primary ? colorScheme.primaryContainer : colorScheme.secondaryContainer;
    final fgColor = primary
        ? colorScheme.onPrimaryContainer
        : colorScheme.onSecondaryContainer;

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: fgColor, size: 28),
              const SizedBox(height: 12),
              Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: fgColor,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  color: fgColor.withAlpha(180),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onClear;

  const _SectionHeader({
    required this.icon,
    required this.title,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 18, color: colorScheme.onSurfaceVariant),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              letterSpacing: 0.5,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        TextButton(
          onPressed: onClear,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            minimumSize: const Size(0, 32),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            'Clear',
            style: TextStyle(
              fontSize: 12,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _RecentFileTile extends StatelessWidget {
  final _RecentFile file;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const _RecentFileTile({
    required this.file,
    required this.onTap,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: colorScheme.secondaryContainer,
        child: Icon(Icons.description_outlined,
            color: colorScheme.onSecondaryContainer, size: 22),
      ),
      title: Text(
        file.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w500),
      ),
      subtitle: Text(
        file.folder,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
      onTap: onTap,
      onLongPress: onRemove,
    );
  }
}
