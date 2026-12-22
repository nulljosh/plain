# Product Hunt: Plain

## Name
Plain

## Tagline (56 chars)
A text editor that writes no editor code

## Description (247 chars)
Open a file, type, save. That's the whole app. Plain reads and writes text, Markdown and code files in place on the Mac, with line, word and character counts and light syntax colouring. No account, no tracking.

## Topics
- Productivity
- Mac
- Developer Tools

## First comment (maker story)
Text editors used to be a solved problem. Now they're a div soup, a browser in a trench coat, or a subscription. I wanted something closer to Sublime Text: open a file, type, save, and get out of the way.

So I built Plain around one idea: a text file is just a string, and the OS already knows how to handle strings better than any app I could write. SwiftUI's DocumentGroup gives me open, save, autosave, rename, Open Recent and iCloud versioning for free. TextEditor gives me undo, redo, selection, find, dictation and VoiceOver, because under the hood it's the same NSTextView and UITextView every native app uses. I added exactly three things on top: a monospaced toggle, a font size stepper, and a status line with counts. That's it.

There's also a small command line tool that shares the same counting logic as the app, so `plain stat` works from a terminal without duplicating anything.

Since the first version it has gained line numbers on iPhone and iPad, an outline, a Markdown preview and more text encodings. A file saves back in the encoding it opened with.

On the Mac, press ⌘↩ in a code file and a model running on your own machine through Ollama fills in at the cursor. No Ollama, nothing happens.

Plain is free on the Mac App Store and on the web.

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
