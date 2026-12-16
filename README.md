<img src="brand/icon.svg" width="80">

![version](https://img.shields.io/badge/version-v3.4.0-blue) [![Tests](https://github.com/nulljosh/plain/actions/workflows/test.yml/badge.svg?branch=main)](https://github.com/nulljosh/plain/actions/workflows/test.yml) ![license](https://img.shields.io/badge/license-Apache%202.0-blue)

A plain text editor for Mac, iPhone and iPad, with the AI you pick. Native, no web view.

[App Store](https://apps.apple.com/app/id6809841903) · [plain.jaybulb.com](https://plain.jaybulb.com)

<p><img src="screenshots/mac-cmdk-done.png" width="520" alt="Plain on the Mac: a function a local model wrote in place with Command-K"> <img src="screenshots/iphone-cmdk.png" width="160" alt="Plain on iPhone"></p>

## Features

- Opens text, Markdown and code and saves them exactly as they were. Colour for code and Markdown.
- **AI you pick:** Claude, Ollama, Apple Intelligence or any OpenAI-style server (Samantha, LM Studio). ⌘K rewrites the line or selection in place, ⇧⌘K opens a sidebar for the whole file, ⌘↩ writes at the cursor. Keys stay in the Keychain.
- **A folder, not just a file** (Mac): ⌃⌘O opens a folder tree, ⌘P quick open, ⇧⌘F find in folder, ⇧⌘H replace in folder with a preview, recent folders. The folder comes back after a relaunch.
- Line numbers, Ln/Col, outline, Go to Line, Markdown preview, and a key row with undo on iPhone.
- Big files keep their colour and stay quick. Five themes, auto-closing brackets, invisibles and a page guide. Settings live in `plain.json`.
- Runs on macOS 14 and iOS 17 or later.

## CLI

```
plain notes.txt          open in Plain
plain stat notes.txt     count lines, words, chars
plain edit notes.txt     edit in the terminal
```

## Build

```
cd ios && xcodegen generate && open Plain.xcodeproj    # macOS 26 / iOS 26
swiftc -O -o plain ios/App/Stats.swift cli/main.swift  # CLI
```

[Architecture](docs/ARCHITECTURE.md) · [Roadmap](docs/roadmap.md) · [Privacy](docs/PRIVACY.md) · [Apache 2.0](LICENSE)
