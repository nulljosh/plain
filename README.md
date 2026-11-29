<img src="brand/icon.svg" width="80">

![version](https://img.shields.io/badge/version-v2.1.0-blue) ![license](https://img.shields.io/badge/license-MIT-green)

# Plain

A native text editor for Mac, iPhone and iPad. No web view.

[Download on the App Store](https://apps.apple.com/app/id6809841903) · [plain.jaybulb.com](https://plain.jaybulb.com)

<p><img src="screenshots/mac-ai.png" width="560" alt="Plain on Mac, with a local model writing code in the AI sidebar"> <img src="screenshots/iphone.png" width="180" alt="Plain on iPhone"></p>

## Features

- Opens `.txt`, `.md` and source files; saves them as-is
- Syntax colour for Markdown and code
- Line numbers, Go to Line, outline, Markdown preview (iOS)
- Line, word and character count
- Open a folder (⌃⌘O): file tree, ⌘P quick open, ⇧⌘F find in folder, recent folders (Mac)
- AI in the toolbar with the model you pick: Claude, Ollama, Apple Intelligence, or any OpenAI-compatible server (Samantha, LM Studio). It reads the file or selection and can write straight into it
- Local code completion with ⌘↩ via Ollama (Mac)
- Stays quick on big files: colour waits for a pause in typing, and turns off past 300 KB
- Settings in `plain.json`

## CLI

```
plain notes.txt          open in Plain
plain stat notes.txt     count lines, words, chars
cat x | plain stat       count stdin
plain edit notes.txt     edit in the terminal
```

## Build

```
cd ios && xcodegen generate && open Plain.xcodeproj    # macOS 26 / iOS 26
swiftc -O -o plain ios/App/Stats.swift cli/main.swift  # CLI
```

[Architecture](docs/ARCHITECTURE.md) · [MIT](LICENSE)
