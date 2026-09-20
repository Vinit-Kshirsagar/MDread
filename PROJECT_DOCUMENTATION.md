# MDread — Comprehensive Project Documentation & Engineering Guide

> **MDread** is a high-performance, cross-platform Markdown editor and reader built with Flutter. It delivers native experiences across **macOS**, **Android**, **Linux**, **Windows**, and the **Web**, featuring GitHub-Flavored Markdown (GFM) AST compilation, synchronized split-view scrolling, smart code editing, file tree exploration, and OS-level file associations.

---

## Table of Contents

1. [Project Overview & Capabilities](#1-project-overview--capabilities)
2. [Architecture & Directory Structure](#2-architecture--directory-structure)
3. [How the System Works](#3-how-the-system-works)
   - [3.1 Parsing & Rendering Pipeline](#31-parsing--rendering-pipeline)
   - [3.2 Smart Markdown Code Editor](#32-smart-markdown-code-editor)
   - [3.3 Synchronized Scrolling Engine](#33-synchronized-scrolling-engine)
   - [3.4 Desktop Workspace Directory Navigation](#34-desktop-workspace-directory-navigation)
   - [3.5 Mobile UX & Android Adaptations](#35-mobile-ux--android-adaptations)
   - [3.6 New Document Creation Workflow](#36-new-document-creation-workflow)
4. [Problems Faced, Root Cause Analysis & Solutions](#4-problems-faced-root-cause-analysis--solutions)
   - [4.1 The macOS Finder "Open With" Problem](#41-the-macos-finder-open-with-problem)
   - [4.2 The macOS App Sandbox Access Restriction](#42-the-macos-app-sandbox-access-restriction)
   - [4.3 The Filesystem Path Mismatch (System Temp vs Container Caches)](#43-the-filesystem-path-mismatch-system-temp-vs-container-caches)
   - [4.4 Flutter Cold-Launch Platform Channel Race Condition](#44-flutter-cold-launch-platform-channel-race-condition)
   - [4.5 Android Scoped Storage & Content URIs](#45-android-scoped-storage--content-uris)
   - [4.6 Editor State Retention & Re-rendering Glitches](#46-editor-state-retention--re-rendering-glitches)
   - [4.7 Dual Scroll Pane Cascading Feedback Loops](#47-dual-scroll-pane-cascading-feedback-loops)
5. [Platform-Specific Configurations](#5-platform-specific-configurations)
6. [Testing & Verification Guide](#6-testing--verification-guide)

---

## 1. Project Overview & Capabilities

MDread is designed to bridge the gap between heavyweight IDEs and lightweight mobile text viewers. It provides:

- **Dual-Pane Split Editing**: Edit raw Markdown on the left with live, debounced GFM preview rendering on the right.
- **Proportional Scroll Synchronization**: Smoothly keeps editor and preview viewports aligned while editing or reading.
- **GitHub Flavored Markdown (GFM)**: Tables, task lists with checkboxes, autolinks, strikethrough, fenced code blocks with language-specific syntax highlighting, and custom extended footnotes (`[^1]`).
- **Desktop Sidebar Navigation**: Recursive, collapsible directory tree allowing users to browse and switch between Markdown files in a workspace folder.
- **Mobile First UX for Android**: Material 3 adaptive UI with touch-optimized folder drawers, dynamic search filters, and recent files persistence.
- **Native OS Integration**: Drag-and-drop file ingestion on desktop, Android `ACTION_VIEW` intent filters, and Finder "Open With" document associations on macOS.

---

## 2. Architecture & Directory Structure

MDread follows a **Modular Reactive Component Pattern** separating platform orchestration, parsing pipelines, editor components, and touch/desktop UX:

```text
lib/
├── main.dart                  # Application entry point, global theme state, platform routing, macOS file polling
├── drop/
│   └── drop_shell.dart        # Desktop drag-and-drop ingestion wrapper (desktop_drop)
├── editor/
│   ├── editor_pane.dart       # Raw Markdown code editor with syntax highlighting & auto-indent
│   └── editor_split_view.dart # Layout switcher (Edit/Split/Preview), split slider & synchronized scroller
├── preview/
│   ├── markdown_preview.dart  # Markdown preview pane rendering GFM AST + custom extensions
│   ├── markdown_theme.dart    # GitHub Light & Dark themes mapped to MarkdownStyleSheet
│   ├── syntax_highlighter.dart# Custom AST builders for code blocks & syntax highlighting (highlight)
│   └── footnote_extension.dart# AST block & inline parsers for footnotes ([^1])
├── sidebar/
│   └── file_sidebar.dart      # Desktop recursive directory tree explorer
└── mobile/
    ├── home_screen.dart       # Android landing view with recent documents & folder launcher
    ├── reader_screen.dart     # Mobile full-screen reader Scaffold with Drawer integration
    └── folder_browser.dart    # Touch-friendly collapsible folder tree with live search filtering
```

### High-Level Component Flowchart

```mermaid
flowchart TD
    AppStart["MDreadApp (main.dart)"]

    subgraph Platform Routing
        PlatformCheck{"Platform Check"}
        AppStart --> PlatformCheck
        PlatformCheck -->|isMobile (Android/iOS)| MobileHome["MobileHomeScreen"]
        PlatformCheck -->|isDesktop (macOS/Win/Linux)| DesktopShell["_AppShell"]
    end

    subgraph Native Event Ingestion
        FinderOpen["Finder 'Open With' / Dock drop"] -->|AppDelegate.swift| SwiftCache["Write mdread_pending.json to Container Cache"]
        SwiftCache -->|Poll Timer in main.dart| DesktopShell
        AndroidIntent["Android VIEW Intent"] -->|MethodChannel| MobileHome
    end

    subgraph Desktop Workspace
        DesktopShell --> DropShell["DropTarget (Drag & Drop)"]
        DropShell --> Sidebar["FileSidebar (Directory Tree)"]
        DropShell --> SplitView["EditorSplitView"]
    end

    subgraph Mobile Experience
        MobileHome --> MobileReader["MobileReaderScreen"]
        MobileReader --> DrawerBrowser["MobileFolderBrowser (Drawer)"]
        MobileReader --> SplitView
    end

    subgraph Editor Core
        SplitView --> EditorPane["EditorPane (Raw Input + Syntax Highlighting)"]
        SplitView --> PreviewPane["MarkdownPreview (GFM AST + Footnotes)"]
        EditorPane -.->|Debounced (300ms)| PreviewPane
        EditorPane <===>|Bi-directional Scroll Sync| PreviewPane
    end
```

---

## 3. How the System Works

### 3.1 Parsing & Rendering Pipeline

The Markdown rendering pipeline in `lib/preview/` operates in two sequential stages:

1. **AST Construction (`markdown` package)**:
   - The raw Markdown string is parsed into an Abstract Syntax Tree (AST) of element and text nodes.
   - Configured with `md.ExtensionSet.gitHubFlavored` (`FencedCodeBlockSyntax`, `TableSyntax`, `UnorderedListWithCheckboxSyntax`, `OrderedListWithCheckboxSyntax`, `StrikethroughSyntax`, `AutolinkExtensionSyntax`).
   - Extended with custom footnote parsers (`lib/preview/footnote_extension.dart`):
     - `FootnoteBlockSyntax`: Matches definition blocks (`[^1]: Explanation`).
     - `FootnoteInlineSyntax`: Matches reference identifiers (`[^1]`).

2. **Widget Tree Compilation (`flutter_markdown_plus`)**:
   - The AST nodes are transformed into Flutter widgets using custom `MarkdownElementBuilder` implementations:
     - `CodeElementBuilder`: Detects language tags on code blocks, tokenizes source code via the `highlight` library, and produces a `RichText` span tree matching GitHub's color scheme.
     - `FootnoteRefBuilder` / `FootnoteDefBuilder`: Renders superscript links (`[1]`) that navigate or render definition footers.
   - **Theme Engine (`lib/preview/markdown_theme.dart`)**: Translates official GitHub Light and Dark CSS variables into Flutter `MarkdownStyleSheet` configurations.

### 3.2 Smart Markdown Code Editor

The editor pane (`lib/editor/editor_pane.dart`) leverages `flutter_code_editor` and `highlight/languages/markdown.dart`:

- **Token Highlighting**: Headers, bold/italics, links, blockquotes, and code spans are styled live in the editor using theme-aware text styles.
- **Smart Indentation & List Continuation**:
  - `EditorPane` uses a `FocusNode` with `onKeyEvent` to intercept `LogicalKeyboardKey.enter`.
  - It extracts the current line and evaluates it against regex patterns:
    - Task lists: `^\s*- \[[ xX]\] `
    - Bullet lists: `^\s*[-*+] `
    - Numbered lists: `^\s*(\d+)\. `
  - If the line contains text, pressing Enter automatically inserts a newline with the continued prefix (auto-incrementing numbers for ordered lists).
  - If the line is empty (e.g., user presses Enter on an empty list bullet), the prefix is cleared, performing a list dedent.

### 3.3 Synchronized Scrolling Engine

To provide responsive split-view editing on desktop (`lib/editor/editor_split_view.dart`), both the editor and preview panes report scroll notifications:

1. **Active Scroller Lock (`_activeScroller`)**:
   - When a user touches or wheels over a pane, a `ScrollStartNotification` sets `_activeScroller = 'editor'` or `_activeScroller = 'preview'`.
   - When scrolling stops, `ScrollEndNotification` resets `_activeScroller = null`.
2. **Proportional Mapping**:
   - On `ScrollUpdateNotification`, MDread calculates the scroll percentage:
     $$\text{ratio} = \frac{\text{pixels}}{\text{maxScrollExtent}}$$
   - It sets the opposite pane's scroll position:
     $$\text{targetPixels} = \text{ratio} \times \text{target.maxScrollExtent}$$
   - Because only the pane designated by `_activeScroller` is permitted to drive the other, cascading feedback loops are prevented.

### 3.4 Desktop Workspace Directory Navigation

The sidebar (`lib/sidebar/file_sidebar.dart`) allows full workspace browsing:

- **Directory Tree Generation**: Calls `Directory(rootPath).listSync()` to scan entries, sorting directories first and files alphabetically while filtering out hidden files (`.*`).
- **Indented Depth Hierarchy**: Computes hierarchical depth for each file and assigns left padding (`depth * 16.0`).
- **Stateful Expansion**: Maintains a `Set<String> _collapsed` tracking collapsed folders. Clicking toggles membership and triggers an instant rebuild.
- **Auto-Root Detection**: Whenever a file is opened via system dialogs, drag-and-drop, or Finder "Open With", MDread automatically sets the workspace sidebar root to that file's parent directory (`path.dirname(filePath)`).

### 3.5 Mobile UX & Android Adaptations

Android devices feature fundamentally different interaction paradigms:

- **`MobileHomeScreen`**: Displays recently viewed files and folders saved in `shared_preferences`, with quick-action cards to pick files or folders.
- **`MobileReaderScreen`**: A distraction-free full-screen reader with an adaptive `Drawer` hosting `MobileFolderBrowser`.
- **`MobileFolderBrowser`**: Enforces Material 3 48dp minimum touch targets, animated chevron expansion, and a live search bar that flattens and filters the directory tree.
- **Mobile Export**: Uses `share_plus` to export Markdown documents through the native Android system share sheet.

### 3.6 New Document Creation Workflow

MDread provides cross-platform document creation (`_newFile`):

- **Desktop (macOS/Windows/Linux)**: Invokes `FilePicker.platform.saveFile()` with `untitled.md`. Once the user selects a destination, MDread creates an empty file on disk, binds `_currentFilePath`, resets `_content = ''`, updates the sidebar root to the chosen folder, and focuses the editor.
- **Mobile (Android)**: Clears `_currentFilePath` and editor state for an in-memory document, which can subsequently be saved or exported via the system share sheet.

---

## 4. Problems Faced, Root Cause Analysis & Solutions

During development and native integration, several complex cross-platform challenges arose. Below is a detailed breakdown of each problem, why it occurred, and how it was resolved.

---

### 4.1 The macOS Finder "Open With" Problem

#### Symptom
When users right-clicked a `.md` file in Finder and selected **Open With → MDread**, the app launched, but it displayed the default sample document instead of reading the selected file.

#### Root Cause
1. **Missing Document Types**: macOS requires applications to explicitly declare supported Uniform Type Identifiers (UTIs) and document types in `Info.plist`. Without `CFBundleDocumentTypes`, LaunchServices does not associate the app with `.md` extensions.
2. **API Evolution**: macOS historically notified applications of file opens via `application(_:openFile:)`. Modern macOS versions (macOS 10.13+) prioritize `application(_:open:urls:)`. If only the legacy method is implemented, modern Finder events may be skipped.

#### Solution
- Added `CFBundleDocumentTypes` and `UTImportedTypeDeclarations` in [`macos/Runner/Info.plist`](file:///Users/vinitk/Developer/md-reader/macos/Runner/Info.plist), conforming to `net.daringfireball.markdown`, `com.example.mdread.markdown`, and `public.plain-text`.
- Implemented all three AppKit delegate hooks in [`macos/Runner/AppDelegate.swift`](file:///Users/vinitk/Developer/md-reader/macos/Runner/AppDelegate.swift):
  - `application(_:openFile:)`
  - `application(_:openFiles:)`
  - `application(_:open:urls:)`

---

### 4.2 The macOS App Sandbox Access Restriction

#### Symptom
Even after intercepting the file path in `AppDelegate`, passing the path to Dart and attempting `File(path).readAsString()` resulted in silent read failures or sandbox permission violations (`Operation not permitted`).

#### Root Cause
macOS App Sandboxing (`com.apple.security.app-sandbox`) applies strict boundary restrictions:
- When a user double-clicks or selects "Open With" in Finder, macOS temporarily grants the native host process an OS security token to access that specific file.
- However, that security-scoped permission exists **only within the native AppKit main thread context**.
- Dart runs in an independent isolate. When Dart subsequently attempts a raw POSIX read via `dart:io` on that path, macOS denies permission because the sandbox token is not inherited by Dart's isolate.

#### Solution
Instead of passing the file path to Dart and expecting Dart to read the file:
1. **Swift reads the file content immediately** inside `AppDelegate.swift` while the native OS permission grant is fully active:
   ```swift
   var content = ""
   do {
     content = try String(contentsOfFile: path, encoding: .utf8)
   } catch {
     content = "# Error reading file\n\n```\n\(error)\n```"
   }
   ```
2. Swift packages both `path` and `content` into a dictionary:
   ```swift
   let info: [String: Any] = ["path": path, "content": content]
   ```
3. Dart receives the already-read string content, bypassing filesystem read restrictions entirely.

---

### 4.3 The Filesystem Path Mismatch (System Temp vs Container Caches)

#### Symptom
During an initial fix attempt, Swift wrote the pending file payload to disk so Dart could read it on startup. However, Dart consistently reported: `no pending temp file found`.

#### Root Cause
A directory path divergence between native AppKit and Flutter's `path_provider`:
- In Swift, `NSTemporaryDirectory()` resolved to the system-wide temporary folder:
  `/var/folders/xx/xxxx/T/mdread_pending.json`
- In Dart, `getTemporaryDirectory()` inside a sandboxed macOS application resolved to the app's sandboxed container caches directory:
  `/Users/vinitk/Library/Containers/com.kamerade.MDread/Data/Library/Caches/com.kamerade.MDread/`
- Because macOS sandboxing isolates the container from arbitrary `/var/folders/` access, Swift was writing to a location Dart could neither see nor access.

#### Solution
Synchronized Swift's output directory to target the exact sandboxed Caches directory that `path_provider` uses:
```swift
private lazy var pendingFilePath: String = {
  let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
  let bundleId = Bundle.main.bundleIdentifier ?? "mdread"
  let dir = caches.appendingPathComponent(bundleId)
  try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true, attributes: nil)
  return dir.appendingPathComponent("mdread_pending.json").path
}()
```
Both Swift and Dart now reference the identical path:
`<CachesDir>/<BundleID>/mdread_pending.json`.

---

### 4.4 Flutter Cold-Launch Platform Channel Race Condition

#### Symptom
When the application was launched fresh from Finder (cold launch), `MethodChannel.invokeMethod("openFile")` failed to reach Dart.

#### Root Cause
A lifecycle race condition between the native OS and the Flutter engine:
```mermaid
sequenceDiagram
    participant Finder as macOS Finder
    participant Swift as AppDelegate (Native)
    participant Engine as Flutter Engine
    participant Dart as Dart Isolate (main.dart)

    Finder->>Swift: application(_:open:urls:)
    Note over Swift: Native app process starts
    Swift-->>Engine: Launches engine
    Note over Swift: If Swift calls channel.invokeMethod here...
    Swift-xDart: Dropped! (Dart not yet running)
    Engine->>Dart: main() -> runApp()
    Note over Dart: Registers MethodCallHandler (Too late!)
```
The AppKit delegate receives the open event *before* the Flutter engine finishes initializing and executing Dart's `main()`. Method channel pushes sent during this window disappear because no handler is registered yet.

#### Solution: Decoupled Cache Polling
We eliminated method channel timing dependencies altogether for file handoff:
1. **Swift always writes** `mdread_pending.json` into the shared sandboxed cache folder.
2. **Dart polls the directory** on startup and periodically every second:
   ```dart
   void _setupMacosFilePolling() {
     _checkTempFile();
     _macosFilePollTimer = Timer.periodic(const Duration(seconds: 1), (_) {
       _checkTempFile();
     });
   }
   ```
3. When `_checkTempFile()` detects `mdread_pending.json`:
   - It decodes the JSON payload `{path, content}`.
   - Deletes the file immediately to prevent duplicate reads.
   - Directly calls `_shellKey.currentState!.loadFileInfo(path, content)`.
4. This architecture works identically for **cold launches** (file waiting on startup) and **hot launches** (file written while app is running).

---

### 4.5 Android Scoped Storage & Content URIs

#### Symptom
Opening files or directories on Android devices via external file managers crashed with `PathNotFoundException` or returned empty content.

#### Root Cause
Starting with Android 10 (API 29) and Android 11 (API 30), Android enforces **Scoped Storage**:
- File managers and external intents pass `content://` URIs (Storage Access Framework) instead of direct POSIX paths (`/storage/emulated/0/...`).
- Dart's `dart:io` `File` and `Directory` APIs cannot parse or read `content://` URIs.

#### Solution
1. **Byte-Level Ingestion**: Updated `_openFile()` to prioritize reading memory bytes from `FilePickerResult.files.first.bytes`:
   ```dart
   if (picked.bytes != null && picked.bytes!.isNotEmpty) {
     content = utf8.decode(picked.bytes!, allowMalformed: true);
   } else if (picked.path != null) {
     content = await File(picked.path!).readAsString();
   }
   ```
2. **Intent Content Resolution**: On Android, `MainActivity.kt` captures incoming `ACTION_VIEW` intents, resolves the stream via Android's `ContentResolver.openInputStream(uri)`, reads the text bytes natively, and passes the raw text to Dart over `com.example.mdread/intent`.

---

### 4.6 Editor State Retention & Re-rendering Glitches

#### Symptom
When opening a second file while another file was already open, the editor occasionally retained old text, cursor positions, or failed to update the syntax-highlighted tree.

#### Root Cause
Flutter's `StatefulWidget` lifecycle optimizes widget rebuilding. When `EditorSplitView` received new text via `didUpdateWidget`, the underlying `CodeController` in `_EditorPaneState` did not consistently flush its undo history, span cache, and selection offsets.

#### Solution: Key-Based Widget Reconstruction
Introduced an explicit invalidation counter `_fileLoadCount`:
```dart
int _fileLoadCount = 0;

void loadFileInfo(String filePath, String content) {
  setState(() {
    _currentFilePath = filePath;
    _currentFileName = p.basename(filePath);
    _content = content;
    _fileLoadCount++; // Invalidate key
  });
}
```
In the widget tree:
```dart
EditorSplitView(
  key: ValueKey(_fileLoadCount),
  initialContent: _content,
  onChanged: (newContent) => _content = newContent,
)
```
Incrementing `_fileLoadCount` assigns a new `ValueKey`, forcing Flutter to cleanly tear down and reconstruct the entire editor sub-tree with fresh controllers whenever a document opens.

---

### 4.7 Dual Scroll Pane Cascading Feedback Loops

#### Symptom
Scrolling the editor pane caused the preview pane to jump violently, creating erratic bouncing and frozen UI threads.

#### Root Cause
Circular scroll events:
1. User scrolls Editor $\rightarrow$ triggers `ScrollUpdateNotification`.
2. Editor notification calls `previewController.jumpTo()`.
3. Preview `jumpTo()` triggers a programmatic `ScrollUpdateNotification` on the Preview pane.
4. Preview notification calls `editorController.jumpTo()`.
5. Infinite reciprocal loop locks the UI thread.

#### Solution
Enforced strict mutual exclusion via `_activeScroller`:
- Only the pane that received the original user touch or mouse-wheel gesture (`ScrollStartNotification`) is tagged as `_activeScroller`.
- Notifications from the non-active pane are discarded.
- Only when `ScrollEndNotification` fires is `_activeScroller` cleared.

---

## 5. Platform-Specific Configurations

### macOS Configuration

#### `macos/Runner/Info.plist`
Registers document type associations and UTIs for Markdown:
```xml
<key>CFBundleDocumentTypes</key>
<array>
  <dict>
    <key>CFBundleTypeExtensions</key>
    <array>
      <string>md</string>
      <string>markdown</string>
    </array>
    <key>CFBundleTypeIconSystemName</key>
    <string>doc.text</string>
    <key>CFBundleTypeName</key>
    <string>Markdown Document</string>
    <key>CFBundleTypeRole</key>
    <string>Editor</string>
    <key>LSHandlerRank</key>
    <string>Alternate</string>
    <key>LSItemContentTypes</key>
    <array>
      <string>net.daringfireball.markdown</string>
      <string>com.example.mdread.markdown</string>
    </array>
  </dict>
</array>
<key>UTImportedTypeDeclarations</key>
<array>
  <dict>
    <key>UTTypeConformsTo</key>
    <array>
      <string>public.plain-text</string>
    </array>
    <key>UTTypeDescription</key>
    <string>Markdown Document</string>
    <key>UTTypeIdentifier</key>
    <string>com.example.mdread.markdown</string>
    <key>UTTypeTagSpecification</key>
    <dict>
      <key>public.filename-extension</key>
      <array>
        <string>md</string>
        <string>markdown</string>
      </array>
      <key>public.mime-type</key>
      <array>
        <string>text/markdown</string>
        <string>text/x-markdown</string>
      </array>
    </dict>
  </dict>
</array>
```

#### `macos/Runner/DebugProfile.entitlements` & `Release.entitlements`
Enables user-selected file read/write and network access:
```xml
<key>com.apple.security.app-sandbox</key>
<true/>
<key>com.apple.security.files.user-selected.read-write</key>
<true/>
<key>com.apple.security.network.client</key>
<true/>
```

---

### Android Configuration

#### `android/app/src/main/AndroidManifest.xml`
Registers file-open intent filters for `.md` documents and mime types:
```xml
<intent-filter>
    <action android:name="android.intent.action.VIEW" />
    <category android:name="android.intent.category.DEFAULT" />
    <category android:name="android.intent.category.BROWSABLE" />
    <data android:scheme="file" />
    <data android:scheme="content" />
    <data android:mimeType="text/markdown" />
    <data android:mimeType="text/x-markdown" />
    <data android:mimeType="text/plain" />
    <data android:pathPattern=".*\\.md" />
</intent-filter>
```

---

## 6. Testing & Verification Guide

### 1. Static Analysis
Run Flutter's analyzer to confirm clean typing and no lint regressions:
```bash
flutter analyze
```

### 2. Testing macOS Finder Integration
To register the debug build with macOS LaunchServices:
```bash
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f build/macos/Build/Products/Debug/MDread.app
```

Verify **Cold Launch**:
1. Completely quit MDread (`killall MDread` or Command+Q).
2. Run in terminal:
   ```bash
   open -a build/macos/Build/Products/Debug/MDread.app /path/to/test.md
   ```
3. MDread launches and displays `test.md` immediately.

Verify **Hot Launch**:
1. With MDread already running, open another file:
   ```bash
   open -a build/macos/Build/Products/Debug/MDread.app /path/to/another.md
   ```
2. MDread swaps to `another.md` within 1 second and sets the sidebar root to the new file's folder.

### 3. Testing New File Creation
1. Click the **+** (New File) icon in the AppBar.
2. Select destination and filename in the native system dialog.
3. Confirm that the file is created on disk, opened in the editor, and listed in the sidebar.
