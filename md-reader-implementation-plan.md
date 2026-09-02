# MDread (Markdown Reader/Editor) — Implementation Plan

A Flutter-based app: native macOS desktop app + companion web app, both offering GitHub-style edit/preview for `.md` files.

**Stack:** Flutter (macOS + Web targets, single codebase where possible)
**Core packages:** `markdown_widget` or `flutter_markdown`, `flutter_code_editor` or `code_text_field`, `highlight`, `file_selector`, `desktop_drop`, `macos_ui`, `watcher` (file-watching), `path_provider`

---

## Phase 0 — Project Setup

- [x] Create Flutter project with macOS and Web platforms enabled (`flutter create --platforms=macos,web`)
- [x] Set up folder structure: `lib/core` (parsing/rendering shared logic), `lib/editor`, `lib/preview`, `lib/desktop` (macOS-only code), `lib/web` (web-only code)
- [x] Add core dependencies to `pubspec.yaml`: markdown renderer, code editor, syntax highlighter
- [x] Set up conditional imports pattern for platform-specific code (`dart:io` vs `dart:html` split)
- [x] Initialize git repo, add `.gitignore` for Flutter/Xcode build artifacts
- [x] Decide on app name, bundle identifier (e.g. `com.kamerade.MDread`)
- [x] Set up basic CI (optional): GitHub Actions to run `flutter analyze` and `flutter test` on push

---

## Phase 1 — Core Markdown Parsing & Preview Rendering

- [x] Integrate markdown parser package and render a static `.md` string to a scrollable preview widget
- [x] Support core GFM syntax: headings, bold/italic, lists (ordered/unordered/nested), links, images, blockquotes, horizontal rules
- [x] Support tables (GFM tables)
- [x] Support task lists (`- [ ]` / `- [x]`) with checkbox rendering
- [x] Support fenced code blocks with language-tagged syntax highlighting (`highlight` package)
- [x] Support inline code spans
- [x] Support footnotes
- [x] Port `github-markdown-css` values into a Flutter `TextStyle`/`ThemeData` equivalent (font sizes, line-height, spacing between block elements, blockquote left-border styling, code block background)
- [x] Build a light theme and a dark theme matching GitHub's own light/dark preview styles
- [x] Write a small test suite: feed sample `.md` fixtures through the renderer and snapshot-test output

---

## Phase 2 — Editor Pane + Split View

- [x] Integrate code editor widget (`flutter_code_editor` or `code_text_field`) as the raw markdown input pane
- [x] Add markdown-aware syntax highlighting in the editor (headers, emphasis markers, links, code fences colored distinctly)
- [x] Add line numbers in the gutter
- [x] Build the Edit/Preview mode switcher: tabs for narrow windows, side-by-side split for wide windows
- [x] Implement a draggable divider for the split view (resizable pane widths)
- [x] Wire editor content changes to live-update the preview pane (debounced, so it's not re-parsing on every keystroke)
- [x] Implement synchronized scrolling between editor and preview
- [x] Add basic editor conveniences: auto-indent on new list items (Enter continues list prefix; empty item dedents)
- [x] Add "Save" (write changes back to the original file) and "Save As"
- [x] VS Code-style file tree sidebar (open folder, collapsible dirs, highlight active file)
- [x] Dark/Light mode toggle button in AppBar

---

## Phase 3 — macOS Desktop Integration

- [x] Implement native file-open dialog (`file_selector`) for opening `.md` files
- [x] Implement drag-and-drop of a `.md` file onto the app window (`desktop_drop`)
- [ ] Register `.md` as an openable file type in `Info.plist` (`CFBundleDocumentTypes`) so double-click and "Open With" work from Finder
- [ ] Handle app launch with a file argument (when opened via Finder double-click, not just via in-app open dialog)
- [ ] Build a proper native-feeling menu bar (File > Open, Save, Save As; Edit > standard shortcuts; View > toggle Edit/Preview) using `macos_ui` or native `PlatformMenuBar`
- [ ] Add file-watching (`watcher` package): detect external changes to the open file on disk and prompt to reload
- [ ] Set up app icon and window traffic-light/title bar styling to feel native
- [ ] Handle unsaved-changes warning on close/switch-file

---

## Phase 4 — Search

- [ ] Add in-editor find (Cmd+F): highlight all matches in the raw markdown text, jump between matches
- [ ] Add find-and-replace in the editor (single replace + replace-all)
- [ ] Add in-preview search: highlight matching text in the rendered output (separate from editor search, since rendered text ≠ raw markdown)
- [ ] Add match count indicator ("3 of 12") and next/previous navigation buttons or keyboard shortcuts
- [ ] Add case-sensitive and whole-word toggle options for search
- [ ] (Optional, later) Add a "search across recent files" / multi-file search if the app grows a file-list sidebar

---

## Phase 5 — Polish & Extra Markdown Features

- [ ] Add YAML frontmatter parsing and display it as a distinct styled block (not raw code) at the top of preview
- [ ] Add Mermaid diagram rendering support in preview (render via a bundled JS engine or an SVG-generating package)
- [ ] Add KaTeX/LaTeX math rendering support (inline `$...$` and block `$$...$$`)
- [ ] Add a distinctive visual theme option beyond default GitHub look (custom typography/reading mode) — differentiate from generic previewers
- [ ] Add a recent-files list on app launch
- [ ] Add basic settings: font size, editor theme, preview theme toggle
- [ ] Performance pass: test with a large `.md` file (5000+ lines) to confirm editor and preview stay responsive

---

## Phase 6 — Web App

- [ ] Set up `flutter build web` target reusing the same editor/preview widgets from the Mac app
- [ ] Replace native file dialogs with browser file input (`<input type="file">` via `file_picker` web support) and browser drag-and-drop
- [ ] Handle "Save" on web (trigger a browser file download of edited content, since there's no direct filesystem write)
- [ ] Confirm Mermaid/KaTeX rendering works correctly under Flutter Web (may need JS interop instead of the native plugin used on Mac)
- [ ] Confirm search (Phase 4) works identically on web
- [ ] Responsive layout pass: make sure split view collapses sensibly on narrow/mobile browser widths
- [ ] Deploy to **Vercel** (recommended for easiest flow: connect the GitHub repo, set build command to `flutter build web`, output directory `build/web` — auto-deploys on every push, zero server config)
- [ ] Set up a custom domain or use the free `*.vercel.app` subdomain for v1

---

## Phase 7 — Distribution (Mac)

- [ ] Build a release `.app` for macOS (`flutter build macos --release`)
- [ ] Package the `.app` into a `.dmg` (e.g. with `create-dmg` CLI tool for a clean drag-to-Applications installer window)
- [ ] Create a GitHub repo Releases page; upload the `.dmg` there with a version tag
- [ ] Write a short README covering: download link, and the Gatekeeper workaround (right-click → Open, since the app isn't notarized yet without a paid Developer account) so first-time users aren't confused
- [ ] (Later, once there's real usage) Revisit Apple Developer Program enrollment + notarization + Homebrew Cask — not needed for an initial free GitHub-hosted release

---

## Notes for the coding agent

- Build and validate each phase before moving to the next — Phase 1 and 2 are the real core; everything else layers on top.
- Keep platform-specific code (`dart:io` file access vs web file APIs) behind a shared interface so Phase 6 (Web App) doesn't require rewriting Phase 1–3 logic.
- Prioritize Phase 3's file-type registration and drag-and-drop early even though it's "later" in the list — it's the single biggest reason this app is worth using over just opening `.md` in a text editor.
- Distribution stays simple for v1: a `.dmg` on GitHub Releases for Mac, a Vercel deploy for web. No Apple Developer Program, notarization, or Homebrew needed until there's real usage to justify it.
