# Plain roadmap

## Next
- [ ] QA the real app: nobody has launched it since the 2026-11-29 Mac fixes (#21 #22 #23 #25). Dad's Mac is macOS 13 and can't run it; use Joshua's Mac or a cloud QA workflow (ad-hoc signed so the sandbox applies).
- [ ] Refresh README screenshots from that QA run.
- [ ] Landing footer animation: more variance and detail.
- [ ] TUI (only a CLI exists: `plain <file>`, `plain stat`).
- [ ] Ship 2.1.0 (graphite icon, blue caret, Files folder that persists, ⌘P quick open, ⇧⌘F find in folder, simpler toolbar, Agent on the right model) for iOS and Mac. Needs Xcode 26, so archive and upload from Joshua's Mac; Dad's Mac has Xcode 15.2. One submission a week: 1.1.0 went live 2026-11-29.
- [ ] Windowed large-file mode: colour only the visible range so big files keep colour (profiled 2026-11-29, highlight is linear at 1.3 s/MB).

## UI gaps (mobbin, 2026-11-29)

From the App Store screens of Runestone, Textastic, Drafts, iA Writer, Bear, Kodex, CotEditor, BBEdit, Obsidian and Ulysses. One row per minor release; daily-touch first.

| Gap | Who has it | Size | Status |
|---|---|---|---|
| AI sheet: empty state, title "AI", tidy toggle row | Drafts, Bear (every pane has an empty state) | S | Done 2.2.0 |
| Caret position (Ln, Col) in the footer | Runestone, Textastic, CotEditor | S | Done 2.2.0 |
| Undo and redo in the iOS key row | Runestone, Drafts, Textastic | S | Done 2.4.0 |
| Line numbers on by default for code | Runestone, Textastic, Kodex | S | Done 2.4.0 |
| Auto-close brackets and quotes | Runestone, Textastic, Kodex | M | |
| Highlight the current line on the Mac | Runestone, CotEditor, BBEdit | S | |
| Themes: a few named colour sets, light and dark | Textastic, Drafts, Runestone, iA Writer | M | |
| Regex in Find in Folder, and on iPad | Textastic, BBEdit | M | |
| Show invisibles and a page guide | Runestone, CotEditor, BBEdit | S | |
| Open-file tabs on iPad | Textastic, Kodex | L | |

## Horizons

Where Plain goes after 2.x. The rules hold at every step: native, no web view, opens instantly, plain files on disk, your model or none.

### v5: a code editor you can live in
- The Agent edits across the folder: it proposes changes to several files and you review a diff before anything is written.
- Colour only the visible range, so a 50 MB log keeps its colour and still types instantly.
- iPad gets the folder: tree, ⌘P and ⇧⌘F through a picked folder.
- Split panes and tabs that remember their layout per folder.
- Git status in the tree (changed, new) and a diff view, read-only.
- Go to Definition from a ctags-style index, no language server needed.

### v10: your work, every device
- One workspace across Mac, iPad and iPhone through iCloud Drive, with conflicts shown as a diff.
- The Agent runs small jobs end to end: write the test, run it in the Terminal pane, fix what failed, show the diff.
- Commands from `plain.json`: bind any shell command to a key, run it on the file or the selection.
- Samantha (Turing) ships as a first-class local provider, no server to start.
- Windows and Linux through the Kotlin Multiplatform port.

### v100: the plain text computer
- Notes, code, docs and mail drafts in one editor, all plain files you own.
- Every model is local by default and fast enough to write alongside you as you type.
- Plain still opens in under a second, and a file it saves is still just text.

## Done
- 2026-11-29: 2.3.0 and 2.4.0. ⌘K edits the selection or the caret's line in place from a bar above the text (one undoable replace, skipped if the file changed meanwhile); on iOS it's in the AI menu. First-launch welcome screen (Stocks style) on Mac and iOS. AI sidebar and Output/Terminal start hidden in every window. Find in Folder and Quick Open take focus on open (QA found Find in Folder dropping keystrokes). Undo and redo lead the iOS key row; line numbers on by default.
- 2026-11-29: 2.1.0. AI in the toolbar with your choice of model: Apple Intelligence, Ollama, Claude (your key, `claude-opus-5-5` default, server-side fallback on) or any OpenAI-compatible server such as Samantha (Turing) or LM Studio. Write into document puts replies at the cursor, code only; ⌘↩ writes at the cursor with any provider. On the Mac the AI lives in a right sidebar (⇧⌘K), Output and Terminal stay below (⌘J). Keys in the Keychain. Privacy policy and landing updated. QA'd live: Samantha wrote fib.py inside Plain.
- 2026-11-29: 2.0.0. The Agent works on your text: it reads the selection (or the file), and each reply has Insert at Cursor, which replaces the selection as one undoable edit (Mac and iOS). README features cover the 1.2 to 2.0 work.
- 2026-11-29: 1.9.0. File > Open Recent Folder keeps the last five folders as bookmarks; one that has gone is dropped from the list.
- 2026-11-29: 1.8.0. Typing no longer recolours on every key (measured 1.3 s per MB): colour waits for a 250 ms pause, and files over 300 KB show "Large file: no colour". Open Folder… is ⌃⌘O in the File menu and shows the sidebar.
- 2026-11-29: 1.7.0. The Files sidebar is a folder tree (folders first, Finder order, collapsible) instead of a flat list of names.
- 2026-11-29: 1.6.0. A Find in Folder hit opens its file with the caret on the matching line, whether that file was already open or not.
- 2026-11-29: 1.5.0. ⇧⌘F Find in Folder: searches every text file in the Files folder (skips over 2 MB and non-UTF-8) on a background task; click a hit to open the file. Also in the View menu.
- 2026-11-29: 1.4.0. The Files folder survives a relaunch (security-scoped bookmark, `files.bookmarks.app-scope` entitlement) and follows the folder if it moves. QA relaunches the app and checks the list is still there.
- 2026-11-29: 1.3.0. Mac Agent chat uses Apple's on-device model, then an installed Ollama chat model (it used to send chat to the fill-in base model). Ollama setup errors say what to pull, its size and free disk. ⌘↩ falls back to any installed qwen2.5-coder model. Closes #20.
- 2026-11-29: 1.2.0. ⌘P quick open by filename from the Files folder. The Files sidebar lists a folder you pick (it was always empty under the sandbox). Toolbar cut to Find, View, Text Tools; size, Monospaced and Format on Save moved to a Text menu on the Mac and the View menu on iOS. Older plain.json files gain new settings. QA workflow fails when ⌘S saves nothing.
- 2026-10-05: iOS gets line numbers with a gutter that follows the text, Go to Line, an outline of headings and symbols that jumps the caret, and a read-only Markdown preview (side by side on iPad). The iOS editor is now a wrapped UITextView; TextDocument is unchanged. Unit tests for the line math, outline and preview parsing.
- 2026-09-03: v1.0.0 scaffold. DocumentGroup + TextEditor, iOS+macOS one target, CLI, Stats self-check.
- 2026-09-03: Markdown and code files save in place; UIFileSharingEnabled + LSSupportsOpeningDocumentsInPlace. Syntax highlighting for code/Markdown blocks via regex Highlighter. Local Ollama completion on macOS (⌘↩, qwen2.5-coder). Deployment target bumped to iOS 26/macOS 26. Completions stop at blank line.
- 2026-09-03: Landing page demo. Replaced static screenshot with a live textarea where visitors type, running the same line/word/grapheme counting logic as the native app in JavaScript. Uses Intl.Segmenter for proper grapheme handling. Styled inside device-mac chrome with real title bar and traffic lights. Deployed to plain.heyitsmejosh.com.

## Known
- Title shows "Edited" right after opening any file, plain .txt included, with no attribute mutation on our side (verified 2026-09-03). Comes from the iOS 26 AttributedString TextEditor inside DocumentGroup. Cosmetic. Retest on the next OS point release before working around it.

## Considered
- Rewrite the Mac app in C/C++/Rust. No. It is already native (SwiftUI over AppKit's text view); the language is not where time goes. Revisit only if a measured hot path appears.
- Web: type, edit and use Plain in the browser (a textarea plus the same regex colouring; keep the no-editor-code rule). Deferred; landing demo is sufficient for launch.
- [ ] native (kmp) port, sibling apps have one, this doesn't (project-sync 2026-09-05)

## Ingested 2026-10-16

## Ingested 2026-10-30

## Ingested 2026-10-31
- [ ] Text Editor. Clarify: Joshua's note is only this title and description, is it the App Store subtitle/category, or a feature ask?

## Ingested 2026-11-03

## Ingested 2026-11-06
- [ ] Full rename to Plain.Txt or something simple. About 42 files. Bundle id com.nulljosh.plain stays. Run asc-name-creator first, the store name must be unique.
- [ ] Feature candidates: quick open by filename (Cmd-P), a windowed large-file mode.
- Stack is Swift: SwiftUI shell, UITextView through UIViewRepresentable. Keep it. Profile a very large file before changing anything.

## Stashed 2026-11-07

## Ingested 2026-11-13
- [ ] Note was the title only ("Plaintxt"), written in a run of App Review status checks. Report its review status. Last known (2026-11-08): iOS 1.1.0 in on its last try. Could not re-pull today: the asc API is blocked by an unaccepted Apple agreement (see vault blocked-on-joshua.md).

## Ingested 2026-11-16
- [ ] (Note "Plain") Check the Plaintxt project. Fix the name: just "plain" or something similar. Why does the iOS counterpart keep getting rejected by Apple? Plus QA, a perfect UI and a /mobbin pass.
- [ ] (Plain, Mac) Better error handling and testing with local models: check what models the user has and how much storage they have, and suggest a default/basic model setup. Screenshot shows the Agent pane answering "test 123" with "Model not found. ollama pull qwen2.5-coder:1.5b-base" (notes/attachments/2026-11-16/22068-1.png).
- [ ] (Plain, Mac) Agent chat does not send on Enter, only when clicking the send button. Fix this.
- [ ] (Plain, Mac) Command-S activates but does not create the file: it stays Untitled, no file is made.
- [ ] (Plain, Mac) Color/syntax recognition automatically, before the user even saves: recognize it once the user starts typing, whether plain text, markdown or code.
- [ ] (Plain, Mac) App needs a simpler name (plain). Mac App Store needs more screenshots, and a /mobbin pass.
- [ ] (Plain, Mac) Bottom console/terminal hidden by default, same with the side panel; both enable-able with shortcuts or hotkeys.
- [ ] (Plain, Mac) The Mac app does not close when clicking the red X. Needs lots of QA: it gets a memory leak and freezes.

## Ingested 2026-11-18
- [ ] ? (Note was title only; question: what's needed here?)

## Ingested 2026-11-23

- [ ] **Plain**: Get a domain
  - Fix name on appp store
  - Resolve iOS resolution lol
  - Landing page hero background needs to match Keyrate / Plank with text editor theme.
  - We need a TUI too.
  - GitHub repo needs name fix.
  - Readme is too wordy/spammy.
