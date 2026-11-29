// ⌘K: ask the AI to change just the selection or the caret's line, from a small bar above the text (it pushes the
// text down rather than covering the line you're asking about).
// The side panel talks about the whole file; this edits in place. One undoable replace, applied only if the
// file hasn't changed while the model was thinking.

import SwiftUI

/// What ⌘K works on, captured when the bar opens.
struct InlineTarget {
    let label: String        // "line 12" or "selection, 3 lines"
    let text: String         // the text being rewritten
    let snapshot: String     // the whole file then; a different file now means don't apply
    #if os(macOS)
    let range: Range<AttributedString.Index>
    #else
    let range: NSRange
    #endif
}

enum InlineEdit {
    static let system = "You edit text inside a text editor. Rewrite the text you are given the way the user asks. Reply with only the new text: no explanation, no code fences."

    /// The target goes in the user message with the request (a router model like Samantha reads only that);
    /// the rest of the file rides in the system prompt for models that use it.
    static func run(_ ask: String, target: InlineTarget, ext: String) async throws -> String {
        let reply = try await LLM.chat("\(ask)\n\n\(target.text)",
                                       context: "The whole .\(ext) file, for context:\n\(target.snapshot.prefix(4000))", system: system)
        return fit(LLM.insertable(reply), to: target.text)
    }

    /// A one-line target keeps no trailing newline the model added; anything else is left as the model wrote it.
    static func fit(_ new: String, to old: String) -> String {
        old.hasSuffix("\n") ? new : String(new.reversed().drop { $0.isNewline }.reversed())
    }

    static func label(_ text: String, line: Int) -> String {
        let n = text.split(separator: "\n", omittingEmptySubsequences: false).count
        return n > 1 ? "selection, \(n) lines" : (text.isEmpty ? "line \(line)" : "selection")
    }
}

struct InlineAIBar: View {
    let target: InlineTarget
    @Binding var prompt: String
    let working: Bool
    let submit: () -> Void
    let cancel: () -> Void
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "sparkles").foregroundStyle(.tint)
            TextField("Edit \(target.label): make it shorter, add types, fix the bug…", text: $prompt)
                .textFieldStyle(.plain)
                .focused($focused)
                .onSubmit(submit)
                .disabled(working)
            if working { ProgressView().controlSize(.small) }
            Button(action: cancel) { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
                .help("Close (Esc)")
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(.separator))
        .shadow(color: .black.opacity(0.18), radius: 16, y: 6)
        .frame(maxWidth: 560)
        .padding(.horizontal, 16).padding(.vertical, 8)
        .onAppear { focused = true }
        .transition(.move(edge: .top).combined(with: .opacity))
    }
}

extension EditorView {
    var inlineBar: some View {
        Group {
            if let t = inlineTarget {
                InlineAIBar(target: t, prompt: $inlinePrompt, working: inlineWorking,
                            submit: runInline, cancel: { inlineTarget = nil; inlinePrompt = "" })
            }
        }
        .animation(.snappy(duration: 0.2), value: inlineTarget == nil)
    }

    func startInline() {
        #if os(macOS)
        let s = String(text.characters)
        let range: Range<AttributedString.Index>
        switch selection.indices(in: text) {
        case .ranges(let rs) where !(rs.ranges.first?.isEmpty ?? true): range = rs.ranges.first!
        case .insertionPoint(let i): range = Self.lineRange(text, at: i)
        default: return
        }
        let body = String(text[range].characters)
        let line = text.characters[text.startIndex..<range.lowerBound].filter(\.isNewline).count + 1
        inlineTarget = InlineTarget(label: InlineEdit.label(isLine(range) ? "" : body, line: line), text: body, snapshot: s, range: range)
        #else
        inlineTarget = controller.inlineTarget()
        #endif
    }

    func runInline() {
        guard let t = inlineTarget, !inlinePrompt.trimmingCharacters(in: .whitespaces).isEmpty, !inlineWorking else { return }
        inlineWorking = true
        let ask = inlinePrompt, ext = type.preferredFilenameExtension ?? "txt"
        Task {
            defer { inlineWorking = false }
            do {
                let new = try await InlineEdit.run(ask, target: t, ext: ext)
                #if os(macOS)
                guard String(text.characters) == t.snapshot else { notice = "The file changed; edit not applied"; clearNotice(); return }
                text.transform(updating: &selection) { $0.replaceSubrange(t.range, with: AttributedString(new)) }
                #else
                guard controller.replace(t.range, with: new, ifText: t.snapshot) else { notice = "The file changed; edit not applied"; clearNotice(); return }
                #endif
                inlineTarget = nil; inlinePrompt = ""
            } catch {
                notice = error.localizedDescription; clearNotice()
            }
        }
    }

    #if os(macOS)
    /// One character was just typed at the caret: pair an opener, or step over a closer. Mac's TextEditor has no
    /// delegate to ask first, so this fixes up the text right after the keystroke, against the document's old text.
    func autoPair() {
        // The selection hasn't caught up when this runs, so find the typed character by diffing old and new text.
        guard type.kind == .code else { return }
        let new = Array(text.characters), old = Array(document.text)
        guard new.count == old.count + 1 else { return }
        var p = 0
        while p < old.count && old[p] == new[p] { p += 1 }
        guard Array(new[(p + 1)...]) == Array(old[p...]) else { return }   // one character inserted at p, nothing else
        let typed = new[p], next: Character? = p + 1 < new.count ? new[p + 1] : nil, prev: Character? = p > 0 ? new[p - 1] : nil
        let c = text.characters
        let at = c.index(c.startIndex, offsetBy: p), after = c.index(after: at)
        if Pairs.stepsOver(typed, next: next) {
            text.removeSubrange(at..<after)   // drop the typed closer; the caret goes past the one already there
            let j = text.characters.index(text.startIndex, offsetBy: p + 1)
            selection = AttributedTextSelection(range: j..<j)
            return
        }
        guard let close = Pairs.closer(for: typed, prev: prev, next: next) else { return }
        text.insert(AttributedString(String(close)), at: after)
        let caret = text.characters.index(text.startIndex, offsetBy: p + 1)
        selection = AttributedTextSelection(range: caret..<caret)
    }

    /// The caret's line, newline excluded.
    static func lineRange(_ t: AttributedString, at i: AttributedString.Index) -> Range<AttributedString.Index> {
        let c = t.characters
        var lo = i
        while lo > c.startIndex, !c[c.index(before: lo)].isNewline { lo = c.index(before: lo) }
        var hi = i
        while hi < c.endIndex, !c[hi].isNewline { hi = c.index(after: hi) }
        return lo..<hi
    }

    private func isLine(_ r: Range<AttributedString.Index>) -> Bool {
        guard case .insertionPoint = selection.indices(in: text) else { return false }
        return true
    }
    #endif
}
