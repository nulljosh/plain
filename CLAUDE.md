# Plain

Repo at 3.4.0 on main. 3.3.0 is live on iOS and Mac (ASC 6809841903, approved 2026-12-02). Plain text editor. SwiftUI `DocumentGroup` with a wrapped text view on each platform (`UITextView` in CodeEditor.swift, `NSTextView` in MacCodeEditor.swift), one xcodegen target for iOS and macOS, plus a CLI. No web build. Syntax highlighting (regex + tree-sitter ready), on-save formatting (prettier/black/swiftformat).

## Files

- `ios/App/Document.swift`: `FileDocument`, UTF-8 string in and out, formats on save via Formatter
- `ios/App/EditorView.swift`: the editor screen on both platforms (CodeEditor), monospaced toggle, font size, stats footer, format-on-save toggle (macOS only)
- `ios/App/FolderSearch.swift`, `FolderReplace.swift`: Find and Replace in Folder (Mac). Replace skips any file that changed since its preview
- `ios/App/Formatter.swift`: Shell out to prettier/black/swiftformat; macOS only, gracefully falls back if tool missing or fails
- `ios/App/Highlight.swift`: Regex-based syntax highlighting for code and markdown, language detection via UTType
- `ios/App/Config.swift`: User settings loaded from `~/Library/Application Support/Plain/plain.json`, includes formatter and color preferences
- `ios/App/Stats.swift`: lines/words/graphemes. The only logic. Shared with the CLI
- `ios/Checks/main.swift`: Sanity checks for Formatter and Config
- `cli/main.swift`: `plain <file>` opens in the app, `plain stat [file]` counts

## Layout

Root holds only `CLAUDE.md`, `README.md`, `LICENSE`, `wrangler.toml` and folders. `ios/` app + tests + ExportOptions, `cli/`, `landing/` (plain.jaybulb.com), `brand/` (icon sources, `Plain.icon`, tokens, BRAND.md), `docs/` (roadmap, architecture, money, whitepaper, contributing, security), `launch/`, `metadata/`, `screenshots/`, `tools/` (`deploy.sh`, `ide-demo.py`). The roadmap is `docs/roadmap.md`. New markdown goes in `docs/`, never the root. No AGENTS.md: this repo uses Claude only.

## Build

```bash
cd ios && xcodegen generate
xcodebuild build -scheme Plain -destination 'generic/platform=iOS Simulator' -derivedDataPath /tmp/dd-plain -skipPackagePluginValidation
xcodebuild build -scheme Plain -destination 'platform=macOS' -derivedDataPath /tmp/dd-plain-mac -skipPackagePluginValidation CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY=""
swiftc -O ios/App/Config.swift ios/App/Formatter.swift ios/App/Highlight.swift ios/App/Stats.swift ios/App/Document.swift ios/Checks/main.swift -o /tmp/checks && /tmp/checks
swiftc -O -o plain ios/App/Stats.swift cli/main.swift
```

## Rules

- Never add an editor layer. If a feature needs `NSTextView`/`UITextView`, wrap via `NSViewRepresentable`/`UIViewRepresentable`, keep `TextDocument` untouched.
- Monospace only inside the editor, and only when the user toggles it. Chrome stays system sans.
- Formatting is macOS only (Process API unavailable on iOS). Falls back gracefully on missing tools; save never fails.
- The app is called Plain. "Plaintxt" is the old name: never write it in copy, docs or posts. The App Store listing (ASC 6809841903) still shows it because "Plain" was taken there; the next version needs a new store name.
- The landing follows Joshua Tree's layout in Plain's own blue and greys. Keep the copy short and literal.

## The loop

The live `/loop` state and its restart prompt are in `docs/LOOP-HANDOFF.md`.
