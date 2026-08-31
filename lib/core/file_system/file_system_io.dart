import 'dart:io';
import 'package:watcher/watcher.dart';
import 'file_system_stub.dart';

class FileSystemIo implements FileSystemApi {
  @override
  Future<String?> readFile(String path) async {
    final file = File(path);
    if (await file.exists()) {
      return await file.readAsString();
    }
    return null;
  }

  @override
  Future<void> saveFile(String path, String content) async {
    final file = File(path);
    await file.writeAsString(content);
  }

  @override
  Stream<void> watchFile(String path) {
    final watcher = FileWatcher(path);
    return watcher.events;
  }
}

FileSystemApi getFileSystemApi() => FileSystemIo();
