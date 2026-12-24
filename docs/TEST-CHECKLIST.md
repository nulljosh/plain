# AI test checklist

Run this before each release that touches AI. The automated tests in `ios/Tests/PlainTests.swift` run on every build. The live checks below need a real device and real accounts, so tick them by hand.

## Automated (no setup)

- [ ] `swiftc` checks in CLAUDE.md pass
- [ ] `xcodebuild test` passes on iOS Simulator and macOS
- [ ] `LLMTests` pass. These cover every provider (Automatic, Apple, Ollama, Claude, Custom), every Claude model in `LLM.claudeFallback`, and the wrong-shape and error replies from each server. A stub server stands in for each one.

## Live: Apple Intelligence

Use an iPhone or Mac with Apple Intelligence turned on, running iOS or macOS 26.

- [ ] AI Settings shows "Apple Intelligence" and picks it without a key
- [ ] Ask a question about the open file. A reply appears
- [ ] Press ⌘K on a line. The line is rewritten in place
- [ ] Press ⌘↩. Text is written at the cursor
- [ ] Turn Apple Intelligence off. With Apple picked, the app says "No model is ready." With Automatic, it uses Ollama on the Mac if that is running
- [ ] Nothing leaves the device (check the network with Instruments or a proxy)

## Live: Claude

Needs a real Anthropic API key.

- [ ] Each model you use answers a question. Test at least: the default, one Sonnet, one Fable
- [ ] A wrong key shows "The API key was rejected."
- [ ] No key shows "Add your Claude API key in AI Settings."
- [ ] The key is in the Keychain, not in `plain.json`

## Live: Ollama (this Mac)

- [ ] With Ollama running and a chat model pulled, a question gets a reply
- [ ] With Ollama stopped, the app says "Ollama isn't running."
- [ ] ⌘↩ uses a qwen2.5-coder model and writes at the cursor
- [ ] A model that is not pulled shows "ollama pull <model>"

## Live: Custom (OpenAI-compatible)

Test with LM Studio or another server that has a model loaded.

- [ ] A question gets a reply
- [ ] A wrong base URL shows an error and does not hang
- [ ] An answer of "UNKNOWN" shows "The model had no answer for that."

## Record

For each check, note the app version, the OS version, the model name and the date. Keep the note out of the repo unless it is a bug, and open an issue for each failure.
