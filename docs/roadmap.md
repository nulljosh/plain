# Plain roadmap

Native, no web view, opens instantly, plain files on disk, your model or none. Every row below is one shippable
minor release: built on Mac and iOS where it applies, tested, QA'd in the cloud (GitHub Actions), tagged and pushed.

## Now
- 3.3.0 is live on iPhone and Mac (approved 2026-12-02). App Store Connect, read 2026-12-22: 3.4.0 is not sent to Apple yet on iPhone.
- 3.4 is done and pushed. The loop toward 4.0 is paused until Joshua says go. Nothing goes to App Review without his yes, and the next version needs a new store name.

## 3.x: the editor, finished
| Version | What ships | Size | Issue |
|---|---|---|---|
| 3.1 | Current line highlight on the Mac, and its number set bold in the gutter (iOS has the band already) | S | Done |
| 3.2 | Show invisibles (tabs, spaces, line ends) and a page guide at a column set in plain.json | S | Done |
| 3.3 | Big files keep their colour: colour only the visible range above 300 KB, recolour on scroll | M | Done (#33) |
| 3.4 | Replace in Folder (⇧⌘H): preview every change, then apply as one undoable step per file | M | Done |
| 3.5 | Go to Definition (⌘-click) from a symbol index of the open folder, no language server | M | |
| 3.6 | Git status in the Files tree (changed, new) read from the folder's own .git | M | |
| 3.7 | Diff view: the file against its last save, read-only, side by side | M | |
| 3.8 | iPad gets the folder: pick one, file tree, ⌘P and ⇧⌘F | L | |
| 3.9 | Tabs and split panes that remember their layout per folder (Mac), open-file tabs (iPad) | L | |

## 4.x: the Agent works across files
| Version | What ships | Size |
|---|---|---|
| 4.0 | The Agent proposes edits to several files at once; you review a diff before anything is written | L |
| 4.1 | Agent tools: read a file, search the folder, list the tree (read-only, always on) | M |
| 4.2 | Streaming replies for every provider, with a Stop button | M |
| 4.3 | Agent can run a command in the Terminal pane, only after you press Run on it | M |
| 4.4 | Commands in plain.json: bind any shell command to a key, run it on the file or selection | M |
| 4.5 | Snippets: a word plus Tab expands, defined per language in plain.json | S |
| 4.6 | Samantha as a built-in provider: Plain finds or starts her server, no setup | M |
| 4.7 | Prompt history and saved prompts for ⌘K | S |
| 4.8 | Per-folder Agent instructions from a PLAIN.md in the folder root | S |
| 4.9 | Usage meter for paid providers (tokens and cost per request, from the API's own numbers) | S |

## 5.0: a code editor you can live in
Everything in 3.x and 4.x, shipped to the App Store on both platforms, landing and screenshots redone. The bar: a
week of real work in Plain without reaching for another editor.

## 6 to 10: your work, every device
| Version | Milestone |
|---|---|
| 6 | One workspace across Mac, iPad and iPhone through iCloud Drive, conflicts shown as a diff |
| 7 | The Agent runs small jobs end to end: write the test, run it, fix what failed, show the diff |
| 8 | Share a file live with another Plain on the same network (Bonjour), no account |
| 9 | Windows and Linux through the Kotlin Multiplatform port (the KMP note from 2026-09-05) |
| 10 | The plain text computer: notes, code, docs and drafts in one editor, local models by default, still opens in under a second |

## Design gaps (mobbin, 2026-11-29)
Compared with Runestone, Textastic, Drafts, iA Writer, Bear, Kodex, CotEditor, BBEdit, Obsidian and Ulysses. Seven of
ten are done (2.2 to 2.8); the rest are rows above: current line highlight (3.1), invisibles and page guide (3.2),
iPad tabs (3.9).

## Questions for Joshua
- #35 "Resolve iOS resolution": the App Store screenshots are valid sizes (iPhone 6.5" 1284x2778, iPad 12.9"
  2048x2732). Which resolution is wrong?
- The 2026-10-31 note "Text Editor": App Store subtitle or category, or a feature?

## Known
- Untitled windows show "Edited" before any typing. Retest on the 2.9 NSTextView editor before working around it.

## Considered
- Rewrite in C, C++ or Rust: no. It is native already; the language is not where time goes.
- Plain in the browser: deferred. The landing demo covers it.

## Done
- 3.0 to 3.3 (2026-11-29): builds for macOS 14 and iOS 17 (launch-tested on macOS 15 in the cloud; GitHub has no
  macOS 14 runner left); current line highlight; invisibles and a page guide; big files keep their colour.
- 2.5 to 2.9 (2026-11-29/30): the app is called Plain; Apache 2.0 and a privacy policy; regex in Find in Folder
  (2.6); themes (2.7); auto-closing brackets and quotes (2.8); the Mac editor is a wrapped NSTextView (2.9), which
  fixed typing in new windows and unlocked the lower OS floor. CI gives every push its own run; QA checks typing,
  saving, the folder tree and bracket pairing in the cloud.
- 2.0 to 2.4 (2026-11-29): bring-your-own AI (Claude, Ollama, Apple Intelligence, any OpenAI-style server such as
  Samantha); ⌘K edits in place; AI sidebar; welcome screen; panels start hidden; Ln/Col; undo and redo in the iOS
  key row; line numbers on by default; 2.0.0 builds uploaded to App Store Connect.
- 1.2 to 1.9 (2026-11-29): ⌘P quick open; ⇧⌘F Find in Folder with jump to line; a folder tree that survives a
  relaunch and recent folders; no recolour per keystroke and no colour above 300 KB; Ollama errors that say what to do.
- 1.0 and 1.1 (2026-09 and 10): DocumentGroup editor for Mac and iOS, the CLI, colour, iOS line numbers, Go to Line,
  outline and Markdown preview.
