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

So I built Plain around one idea: a text file is just a string, and the OS already knows how to handle strings better than any app I could write. SwiftUI's DocumentGroup gives me open, save, autosave, rename, Open Recent and iCloud versioning for free. NSTextView and UITextView, the same text views every native app uses, give me undo, redo, selection, find, dictation and VoiceOver.

There's also a small command line tool that shares the same counting logic as the app, so `plain stat` works from a terminal without duplicating anything.

On top of that there are line numbers, an outline, Markdown preview and light colouring for code and Markdown. On the Mac you can open a whole folder and search it.

The AI is the one you pick: Claude, Ollama, Apple Intelligence or any OpenAI-style server. ⌘K rewrites the line or selection in place, and ⌘↩ writes at the cursor.

Plain is free on the App Store for Mac, iPhone and iPad.

## Pricing line
Free.

## Links
- Web: https://plain.jaybulb.com
- App Store: https://apps.apple.com/app/id6809841903
- GitHub: https://github.com/nulljosh/plain
