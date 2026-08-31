abstract class FileSystemApi {
  Future<String?> readFile(String path);
  Future<void> saveFile(String path, String content);
  Stream<void> watchFile(String path);

  factory FileSystemApi() => getFileSystemApi();
}

FileSystemApi getFileSystemApi() => throw UnsupportedError('Cannot create a FileSystemApi');
