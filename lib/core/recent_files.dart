import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

/// A Markdown file the user has opened. Stored with the same key the
/// Android home screen uses, so the two lists stay in sync.
class RecentFile {
  final String path;
  final String name;
  final String folder;
  final DateTime accessedAt;

  const RecentFile({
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

  factory RecentFile.fromJson(Map<String, dynamic> json) => RecentFile(
    path: json['path'] as String,
    name: json['name'] as String,
    folder: json['folder'] as String,
    accessedAt: DateTime.parse(json['accessedAt'] as String),
  );
}

class RecentFilesStore {
  static const storageKey = 'recent_files_v2';
  static const maxCount = 10;

  static Future<List<RecentFile>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(storageKey) ?? [];
    final files = <RecentFile>[];
    for (final entry in raw) {
      try {
        final file = RecentFile.fromJson(
          jsonDecode(entry) as Map<String, dynamic>,
        );
        if (File(file.path).existsSync()) files.add(file);
      } catch (_) {}
    }
    return files;
  }

  /// Moves [path] to the front of the list and persists it.
  static Future<List<RecentFile>> touch(String path) async {
    final files = await load();
    files.removeWhere((file) => file.path == path);
    files.insert(
      0,
      RecentFile(
        path: path,
        name: p.basename(path),
        folder: p.dirname(path),
        accessedAt: DateTime.now(),
      ),
    );
    final trimmed = files.take(maxCount).toList();
    await _save(trimmed);
    return trimmed;
  }

  static Future<List<RecentFile>> remove(String path) async {
    final files = await load();
    files.removeWhere((file) => file.path == path);
    await _save(files);
    return files;
  }

  static Future<void> _save(List<RecentFile> files) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      storageKey,
      files.map((file) => jsonEncode(file.toJson())).toList(),
    );
  }
}
