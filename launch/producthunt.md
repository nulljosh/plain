# Product Hunt: Plain

## Name
Plain

## Tagline (40 chars)
A plain text editor with the AI you pick

## Description (247 chars)
Open a file, type, save. Plain edits text, Markdown and code in place on Mac, iPhone and iPad, with line numbers and light syntax colouring. Bring your own AI: Claude, Ollama, Apple Intelligence or any OpenAI-style server. No account, no tracking.

## Gallery (in this order)
1. `screenshots/mac-cmdk-done.png`: a function written in place with ⌘K
2. `screenshots/mac-ai.png`: the AI sidebar
3. `screenshots/iphone-cmdk.png`: the same file on iPhone

## Topics
- Productivity
- Mac
- Developer Tools

## First comment (maker story)
Text editors used to be a solved problem. Now they're a div soup, a browser in a trench coat, or a subscription. I wanted something closer to Sublime Text: open a file, type, save, and get out of the way.

So I built Plain around one idea: a text file is just a string, and the OS already knows how to handle strings better than any app I could write. SwiftUI's DocumentGroup gives me open, save, autosave, rename, Open Recent and iCloud versioning for free. The editor is the system's own text view, NSTextView on the Mac and UITextView on iPhone and iPad, so undo, redo, selection, dictation and VoiceOver come with it. On top I added line numbers, an outline, Markdown preview, themes and, on the Mac, a folder tree with quick open and find in folder.

There's also a small command line tool that shares the same counting logic as the app, so `plain stat` works from a terminal without duplicating anything.

Since the first version it has gained line numbers on iPhone and iPad, an outline, a Markdown preview and more text encodings. A file saves back in the encoding it opened with.

The AI is whichever one you pick: Claude, Ollama, Apple Intelligence or any OpenAI-style server. ⌘K rewrites the line or selection in place, ⇧⌘K opens a sidebar for the whole file, and ⌘↩ writes at the cursor. Keys stay in the Keychain.

Plain is free on the App Store for Mac, iPhone and iPad.

## Gallery, in order
1. `screenshots/mac-cmdk-done.png`: a function written in place with ⌘K on the Mac
2. `screenshots/mac-ai.png`: the AI sidebar on the Mac
3. `screenshots/iphone-cmdk.png`: the same file on iPhone, with line numbers
4. `screenshots/appstore/iphone-6.5/05-code-outline.png`: the outline on iPhone
5. `screenshots/appstore/ipad-12.9/05-code-line-numbers.png`: code on iPad

Skip the "Launch Notes" shots in `screenshots/appstore/`: their sample text shows the old name.

## Pricing line
Free.

## Links
- Web: https://plain.jaybulb.com
- App Store: https://apps.apple.com/app/id6809841903
- GitHub: https://github.com/nulljosh/plain
