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
    let range: NSRange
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

    /// ⌘K's target in `t`: the selection, or the caret's line without its newline. Shared by both text views.
    static func target(in t: String, selected: NSRange) -> InlineTarget {
        let ns = t as NSString
        var r = selected
        let isLine = r.length == 0
        if isLine {
            r = ns.lineRange(for: NSRange(location: r.location, length: 0))
            while r.length > 0, ns.substring(with: NSRange(location: r.location + r.length - 1, length: 1)).first?.isNewline == true { r.length -= 1 }
        }
        let body = ns.substring(with: r), line = ns.substring(to: r.location).filter(\.isNewline).count + 1
        return InlineTarget(label: label(isLine ? "" : body, line: line), text: body, snapshot: t, range: r)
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

    func startInline() { inlineTarget = controller.inlineTarget() }

    func runInline() {
        guard let t = inlineTarget, !inlinePrompt.trimmingCharacters(in: .whitespaces).isEmpty, !inlineWorking else { return }
        inlineWorking = true
        let ask = inlinePrompt, ext = type.preferredFilenameExtension ?? "txt"
        Task {
            defer { inlineWorking = false }
            do {
                let new = try await InlineEdit.run(ask, target: t, ext: ext)
                guard controller.replace(t.range, with: new, ifText: t.snapshot) else { notice = "The file changed; edit not applied"; clearNotice(); return }
                inlineTarget = nil; inlinePrompt = ""
            } catch {
                notice = error.localizedDescription; clearNotice()
            }
        }
    }
}
