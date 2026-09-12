# MDread — Technical Architecture & Implementation Deep-Dive

This document provides a comprehensive technical overview of **MDread**, a Flutter-based native application for Markdown reading and editing across **macOS**, **Windows**, **Linux**, and **Android**. It details the application architecture, parsing/rendering pipeline, state flows, and key features including synchronized scrolling, native mobile UX, desktop sidebar navigation, and cross-platform file I/O.

---

## 1. High-Level Architecture Overview

MDread follows a **Modular Reactive Component Pattern**. The core codebase lives inside `lib/` and is divided by functional domain and platform-specific UX:

```text
lib/
├── main.dart                  # Application root, theme state, intent handling, and platform routing
├── drop/
│   └── drop_shell.dart        # Drag-and-drop container for desktop
├── editor/
│   ├── editor_pane.dart       # Raw Markdown code editor with syntax highlighting & auto-indent
│   └── editor_split_view.dart # Split view layout controller, mode switcher & scroll synchronizer
├── preview/
│   ├── markdown_preview.dart  # Preview pane renderer using GFM AST + custom extensions
│   ├── markdown_theme.dart    # GitHub Light & Dark ThemeData / MarkdownStyleSheet specifications
│   ├── syntax_highlighter.dart# Custom AST builders for code blocks & syntax highlighting
│   └── footnote_extension.dart# Custom AST syntax parsers & builders for footnotes
├── sidebar/
│   └── file_sidebar.dart      # Desktop: VS Code-style recursive directory tree navigation sidebar
└── mobile/
    ├── home_screen.dart       # Android: Landing page with recent files/folders and intent receiving
    ├── reader_screen.dart     # Android: Full-screen reader with AppBar and Drawer sidebar
    └── folder_browser.dart    # Android: Touch-optimized collapsible folder tree and search
```

### Component Interaction Diagram

```mermaid
flowchart TD
    MDreadApp["MDreadApp (Root State: ThemeMode, Intents)"]
    
    subgraph Desktop Flow
        AppShell["_AppShell (Desktop Container)"]
        DropTarget["DropTarget (desktop_drop)"]
        FileSidebar["FileSidebar (Directory Tree)"]
    end

    subgraph Mobile Flow (Android)
        MobileHome["MobileHomeScreen (Recent Files)"]
        MobileReader["MobileReaderScreen (App Bar + Drawer)"]
        MobileFolderBrowser["MobileFolderBrowser (Drawer Tree)"]
    end

    EditorSplitView["EditorSplitView (ViewMode: Preview / Split / Edit)"]
    EditorPane["EditorPane (CodeController + highlight)"]
    MarkdownPreview["MarkdownPreview (flutter_markdown_plus + markdown AST)"]

    MDreadApp -->|isDesktop| AppShell
    MDreadApp -->|isMobile| MobileHome
    
    AppShell --> DropTarget
    DropTarget --> FileSidebar
    DropTarget --> EditorSplitView
    
    MobileHome -->|On File Open| MobileReader
    MobileReader --> MobileFolderBrowser
    MobileReader --> EditorSplitView

    EditorSplitView -->|ViewMode: Split / Edit| EditorPane
    EditorSplitView -->|ViewMode: Preview / Split| MarkdownPreview
    
    EditorPane -.->|onChanged (debounced 300ms)| EditorSplitView
    EditorSplitView -.->|updates AST data| MarkdownPreview
```

---

## 2. Core Subsystem Implementations

### 2.1 Parsing & Rendering Pipeline

MDread uses a 2-stage parsing and compilation pipeline for Markdown:

1. **AST Construction (`markdown` package)**
   - The input `String` is parsed into an Abstract Syntax Tree (AST) of `Node` objects (element nodes & text nodes).
   - Configured with `md.ExtensionSet.gitHubFlavored` block and inline syntaxes:
     - `FencedCodeBlockSyntax`, `TableSyntax`, `UnorderedListWithCheckboxSyntax`, `OrderedListWithCheckboxSyntax`, `FootnoteDefSyntax`, `StrikethroughSyntax`, `AutolinkExtensionSyntax`.
   - **Custom Syntax Extension (`footnote_extension.dart`)**:
     - `FootnoteBlockSyntax` extends `md.BlockSyntax` to parse definition blocks `[^1]: Note content`.
     - `FootnoteInlineSyntax` extends `md.InlineSyntax` to parse reference tokens `[^1]`.

2. **Widget Tree Compilation (`flutter_markdown_plus`)**
   - The AST is traversed by `MarkdownBuilder` (an implementation of `md.NodeVisitor`).
   - Custom `MarkdownElementBuilder` classes override node-to-widget rendering:
     - `CodeElementBuilder`: Intercepts `<code>` AST nodes. If language-tagged (e.g. ` ```dart `), parses code through `highlight` package and renders a styled `RichText` span tree.
     - `FootnoteRefBuilder` / `FootnoteDefBuilder`: Renders clickable superscript links (`<sup>[1]</sup>`) and styled bottom-page definition blocks.
   - **Theme Engine (`markdown_theme.dart`)**: Maps GitHub's official CSS design token values into `MarkdownStyleSheet` properties for both Light and Dark mode.
   - **Smooth Scrolling**: Implements `BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics())` to ensure a native, fluid scrolling experience, particularly on mobile devices.

---

### 2.2 Raw Code Editor & Syntax Highlighting

The editor pane (`lib/editor/editor_pane.dart`) is built on top of `flutter_code_editor` and `highlight`:

- **Grammar Engine**: Uses `highlight/languages/markdown.dart` to tokenize raw text into semantic tokens (`header`, `emphasis`, `strong`, `link`, `quote`, `code`, `bullet`).
- **Token Theme Mapping**: Maps token keys to custom `TextStyle` dictionaries (`_githubLightEditorTheme` and `_githubDarkEditorTheme`), coloring headers in purple (`#6F42C1`), keywords in red (`#D73A49`), links in blue (`#0366D6`), and inline code blocks in neutral backgrounds.
- **Smart Indentation & List Continuation**:
  - `EditorPane` uses a `FocusNode` with `onKeyEvent` to intercept `LogicalKeyboardKey.enter`.
  - When Enter is pressed, it extracts the current line via string index searching.
  - Matches against regular expression list patterns (`^\s*- \[[ xX]\] `, `^\s*- `, `^\s*(\d+)\. `).
  - **Behavior**:
    - If the list item has content: Appends a newline (`\n`) and automatically inserts the matching prefix (auto-incrementing numbers for ordered lists).
    - If the list item is empty: Removes the prefix on Enter, effectively performing a list dedent.

---

### 2.3 State Management & Routing

MDread manages state across application layers and handles platform-specific routing:

1. **Global App State (`_MDreadAppState`)**:
   - Manages `ThemeMode` (`ThemeMode.light` vs `ThemeMode.dark`) which is persisted via `shared_preferences`.
   - Rebuilds `MaterialApp` with matching `theme` and `darkTheme` specs.
   - Hosts the Android `MethodChannel` for receiving shared files and stores them to route to the Mobile UI.

2. **Platform Routing**:
   - `main.dart` checks `_isMobile` and directs the `MaterialApp` home to either `MobileHomeScreen` (Android) or `_AppShell` (Desktop).

3. **Desktop State (`_AppShellState`)**:
   - Manages active document reference (`_currentFilePath`), string content (`_content`), workspace directory (`_sidebarRootPath`), and sidebar visibility.

4. **Split View State (`_EditorSplitViewState`)**:
   - Manages view layout mode (`Preview`, `Split`, `Edit`), split ratio (`_splitRatio`), and debounced `_previewContent`.

#### Debounced Live Updates

To prevent re-parsing large Markdown files into a new AST widget tree on every single keypress:

```dart
void _onEditorChanged(String newContent) {
  _content = newContent;
  widget.onChanged?.call(newContent); // Notifies Shell/Reader immediately for Save state
  _debounce?.cancel();
  _debounce = Timer(const Duration(milliseconds: 300), () {
    if (mounted) setState(() => _previewContent = _content); // Triggers Preview AST re-parse
  });
}
```

---

### 2.4 Synchronized Scrolling Algorithm

Synchronized scrolling between the raw text editor and the compiled preview widget tree is handled inside `_EditorSplitViewState` using `ScrollNotification` listeners attached to both panes.

```dart
bool _handleScrollNotification(ScrollNotification notification, String source) {
  // Ignore synchronization on narrow (mobile/tabbed) screens
  if (_isNarrow) return false;

  // Track which pane the user is actively touching/scrolling
  if (notification is ScrollStartNotification) {
    _activeScroller ??= source;
  } else if (notification is ScrollEndNotification) {
    if (_activeScroller == source) _activeScroller = null;
  }

  // Sync the opposite pane proportionally
  if (notification is ScrollUpdateNotification && _activeScroller == source) {
    final ePos = _editorScrollController.position;
    final pPos = _previewScrollController.position;
    
    if (source == 'editor') {
      final ratio = ePos.pixels / ePos.maxScrollExtent;
      _previewScrollController.jumpTo(ratio * pPos.maxScrollExtent);
    } else {
      final ratio = pPos.pixels / pPos.maxScrollExtent;
      _editorScrollController.jumpTo(ratio * ePos.maxScrollExtent);
    }
  }
  return false;
}
```

- **Loop Prevention (`_activeScroller`)**: Tracking the active scroller prevents `jumpTo` calls from triggering cascading, infinite scroll loops back and forth.
- **Proportional Mapping**: Maps the `pixels / maxScrollExtent` ratio from one pane directly to the scroll extent of the opposite pane.

---

### 2.5 Desktop File Tree Navigation

The desktop sidebar (`lib/sidebar/file_sidebar.dart`) provides a persistent, recursive directory tree view:

- **Directory Discovery**: Uses `Directory(rootPath).listSync()` to scan the filesystem. Filters out hidden files and non-markdown files. Sorts directories first, then files alphabetically.
- **Recursive Generation**: Builds a flat list of `_TreeEntry` objects with a calculated `depth`. Renders rows with left-padding based on depth (`depth * 16.0`).
- **Interactions**: Tracks collapsed directories in a `Set<String> _collapsed`. Clicking a directory toggles its presence in the set and triggers a tree rebuild.

---

### 2.6 Mobile UX & Android Optimizations

The mobile experience (Android) features a completely distinct UI tailored for touch interfaces:

1. **`MobileHomeScreen`**:
   - A welcome screen featuring a gradient hero banner and primary actions to "Open File" or "Open Folder".
   - **Recent History**: Persists up to 10 recent files and 5 recent folders using `shared_preferences`. History lists are animated (FadeTransition) and allow long-press deletion.
   - **Navigation**: Pushes a `SlideTransition` route to the reader when a file or folder is selected.

2. **`MobileReaderScreen`**:
   - A full-screen Scaffold replacing the desktop AppShell.
   - **AppBar**: Contains back navigation, dynamic title, share/export button, theme toggle, and a hamburger menu to open the Drawer.
   - **Drawer Navigation**: Embeds the `MobileFolderBrowser` as a slide-out side menu, allowing users to switch files without leaving the reader.

3. **`MobileFolderBrowser`**:
   - A touch-optimized version of the desktop sidebar.
   - **Accessibility**: Expands row heights to a minimum of 48dp (Material 3 touch target standards). Uses animated chevron rotations for folder expansion.
   - **Search Filtering**: Includes a search bar that flattens the visible tree and filters `.md` files by name matching.

---

### 2.7 File System I/O, Intents, & Platform Integrations

File operations and system integrations are platform-abstracted:

- **File Picking (`file_picker`)**: Uses native OS file dialog pickers for both files and directories. On Android, this leverages the Storage Access Framework (SAF).
- **Data Reading**: Prioritizes reading from `bytes` if provided by the picker (bypassing scoped-storage or sandboxing path issues), falling back to `File.readAsString` when necessary.
- **Saving / Exporting**:
  - **Desktop**: Supports direct `writeAsString` to the current path, and "Save As" via system dialogs.
  - **Mobile**: Leverages `share_plus` to export the current markdown content to other apps via the Android native share sheet (dumping content to a temporary directory first).
- **Desktop Drag-and-Drop (`desktop_drop`)**: Wraps `_AppShell` in a `DropTarget` widget that captures native macOS/Windows drag events.
- **Android Intents**:
  - `AndroidManifest.xml` includes `<intent-filter>` declarations to catch `VIEW` actions for `.md`, `.markdown`, and `text/markdown` MIME types.
  - A `MethodChannel` (`com.example.mdread/intent`) passes the opened file content to Dart, which `_MDreadAppState` intercepts and passes to `MobileHomeScreen` to immediately push the `MobileReaderScreen`.

---

## 3. Summary of Key Data Flows

| User Action | System Reaction |
|---|---|
| **Type in Editor** | `CodeController` updates text $\rightarrow$ Highlights syntax $\rightarrow$ `_onEditorChanged` triggers 300ms debounce timer $\rightarrow$ Timer elapses $\rightarrow$ `_previewContent` updates $\rightarrow$ AST re-parses & re-renders Preview |
| **Press Enter on List** | Intercepted by `FocusNode` $\rightarrow$ Regex inspects current line $\rightarrow$ If content exists, inserts `\n` + matching prefix $\rightarrow$ If empty, removes prefix |
| **Scroll Editor** | `_handleScrollNotification` fires $\rightarrow$ Checks `_activeScroller` $\rightarrow$ Calculates ratio $\rightarrow$ Calls `jumpTo` on Preview controller $\rightarrow$ Syncs position |
| **Open File Externally (Android)** | Android catches Intent $\rightarrow$ Passes to Flutter `MethodChannel` $\rightarrow$ `_MDreadAppState` receives content $\rightarrow$ Passes to `MobileHomeScreen` via GlobalKey $\rightarrow$ Pushes `MobileReaderScreen` |
| **Open Folder (Mobile)** | `FilePicker` returns path $\rightarrow$ Pushes `MobileReaderScreen` in folder mode $\rightarrow$ `MobileFolderBrowser` scans path $\rightarrow$ Renders collapsible tree in Drawer |
