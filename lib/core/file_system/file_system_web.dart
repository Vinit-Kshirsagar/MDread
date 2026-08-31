import 'dart:async';
import 'package:flutter/foundation.dart';
// Note: We use file_selector package for web file reading/saving, 
// so the path based approach mostly applies to desktop.
import 'file_system_stub.dart';

class FileSystemWeb implements FileSystemApi {
  @override
  Future<String?> readFile(String path) async {
    // For web, file_selector handles XFile loading, path is generally virtual.
    debugPrint('readFile not supported via path on web');
    return null;
  }

  @override
  Future<void> saveFile(String path, String content) async {
    debugPrint('saveFile not supported via path on web');
  }

  @override
  Stream<void> watchFile(String path) {
    // No file watching on web
    return const Stream.empty();
  }
}

FileSystemApi getFileSystemApi() => FileSystemWeb();
