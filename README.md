# MDread

A modern, fast, cross-platform Markdown editor and reader built with Flutter.

MDread provides native Markdown viewing and editing across **macOS**, **Android**, **Linux**, **Windows**, and the **Web**, featuring GitHub-Flavored Markdown (GFM) AST compilation, synchronized split-view scrolling, smart code editing, file tree exploration, and OS-level file associations.

---

## ✨ Features

- **Dual-Pane Split Editing**: Edit raw Markdown on the left with live, debounced GFM preview rendering on the right.
- **Proportional Scroll Synchronization**: Keeps editor and preview viewports perfectly aligned while typing or scrolling.
- **GitHub Flavored Markdown (GFM)**: Tables, task lists with checkboxes, autolinks, strikethrough, fenced code blocks with language-specific syntax highlighting, and custom extended footnotes (`[^1]`).
- **Desktop Sidebar Navigation**: Recursive, collapsible directory tree allowing users to browse and switch between Markdown files in a workspace folder.
- **Mobile First UX (Android)**: Material 3 adaptive UI with touch-optimized folder drawers, dynamic search filters, and recent files persistence.
- **Native OS Integration**: Drag-and-drop file ingestion on desktop, Android `ACTION_VIEW` intent filters, and Finder "Open With" document associations on macOS.
- **New File Creation**: Native desktop file-save dialog to create `.md` files on the fly and instant in-memory document creation on mobile.

---

## 📚 Documentation

For in-depth technical documentation, architectural deep-dives, and troubleshooting logs:

- 📖 **[Project Documentation & Troubleshooting Guide](PROJECT_DOCUMENTATION.md)**: Complete guide covering system architecture, core subsystems, problems faced during development (macOS sandbox, race conditions, path mismatches, Android scoped storage), and how each was fixed.
- 📐 **[Technical Architecture Deep-Dive](TECHNICAL_ARCHITECTURE.md)**: Detailed component interaction models, AST rendering pipeline, and state synchronization flows.

---

## 🚀 Getting Started

### Prerequisites

- Flutter SDK (3.x or higher)
- Xcode (for macOS builds)
- Android Studio / Android SDK (for Android builds)

### Installation & Run

1. **Clone the repository**:
   ```bash
   git clone https://github.com/Vinit-Kshirsagar/MDread.git
   cd MDread
   ```

2. **Get dependencies**:
   ```bash
   flutter pub get
   ```

3. **Run on macOS**:
   ```bash
   flutter run -d macos
   ```

4. **Run on Android**:
   ```bash
   flutter run -d android
   ```

---

## 🛠️ Verification & Testing

Run static analysis:
```bash
flutter analyze
```

Register macOS debug build with Finder LaunchServices:
```bash
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f build/macos/Build/Products/Debug/MDread.app
```
