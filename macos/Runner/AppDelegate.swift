import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {

  /// Matches the path that Dart's getTemporaryDirectory() returns for
  /// this sandboxed app: <CachesDir>/<BundleID>/mdread_pending.json
  private lazy var pendingFilePath: String = {
    let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
    let bundleId = Bundle.main.bundleIdentifier ?? "mdread"
    let dir = caches.appendingPathComponent(bundleId)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true, attributes: nil)
    return dir.appendingPathComponent("mdread_pending.json").path
  }()

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  // Finder "Open With" (older API)
  override func application(_ sender: NSApplication, openFile filename: String) -> Bool {
    writeFile(path: filename)
    return true
  }

  // Multi-file / Dock-drop (older API)
  override func application(_ sender: NSApplication, openFiles filenames: [String]) {
    if let first = filenames.first { writeFile(path: first) }
  }

  // Modern URL API (macOS 10.13+)
  override func application(_ application: NSApplication, open urls: [URL]) {
    if let first = urls.first { writeFile(path: first.path) }
  }

  // MARK: - Helpers

  /// Reads the file content immediately (we have OS-granted access here)
  /// and writes a JSON blob to the app's cache dir for Dart to pick up.
  private func writeFile(path: String) {
    var content = ""
    do {
      content = try String(contentsOfFile: path, encoding: .utf8)
    } catch {
      content = "# Error reading file\n\n```\n\(error)\n```"
    }

    let info: [String: Any] = ["path": path, "content": content]
    do {
      let data = try JSONSerialization.data(withJSONObject: info)
      try data.write(to: URL(fileURLWithPath: pendingFilePath))
    } catch {
      // Failed to write
    }
  }
}

