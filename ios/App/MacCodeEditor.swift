// Mac editor: an NSTextView wrapped for SwiftUI, the twin of the iOS UITextView one (CodeEditor.swift). It edits
// the String the DocumentGroup owns; TextDocument is untouched. A real text view gives the delegate hooks
// SwiftUI's TextEditor hides (bracket pairing before the keystroke lands, the caret, the selection), the system
// find bar, a line-number ruler, and it runs on macOS 14, where the rich TextEditor needs macOS 26.

#if os(macOS)
import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// Lets SwiftUI ask the wrapped text view to do things. Same API as the iOS controller.
final class EditorController: ObservableObject {
    fileprivate weak var textView: NSTextView?
    /// "Ln, Col" for the footer, updated as the caret moves.
    @Published var caret = "Ln 1, Col 1"

    func find() {
        guard let tv = textView else { return }
        tv.window?.makeFirstResponder(tv)
        let item = NSMenuItem()
        item.tag = NSTextFinder.Action.showFindInterface.rawValue
        tv.performTextFinderAction(item)
    }

    var selectedText: String? {
        guard let tv = textView, tv.selectedRange().length > 0 else { return nil }
        return (tv.string as NSString).substring(with: tv.selectedRange())
    }

    /// The text before and after the caret, for ⌘↩.
    var aroundCaret: (prefix: String, suffix: String)? {
        guard let tv = textView else { return nil }
        let ns = tv.string as NSString, at = tv.selectedRange().location
        return (ns.substring(to: at), ns.substring(from: at))
    }

    func inlineTarget() -> InlineTarget? {
        guard let tv = textView else { return nil }
        return InlineEdit.target(in: tv.string, selected: tv.selectedRange())
    }

    func replace(_ r: NSRange, with s: String, ifText before: String) -> Bool {
        guard let tv = textView, tv.string == before else { return false }
        tv.insertText(s, replacementRange: r)
        return true
    }

    func insert(_ s: String) {
        guard let tv = textView else { return }
        tv.insertText(s, replacementRange: tv.selectedRange())
    }

    @discardableResult
    func goTo(line: Int) -> Int {
        guard let tv = textView else { return line }
        let index = LineIndex(tv.string)
        let target = min(max(line, 1), index.count)
        let r = NSRange(location: index.offset(ofLine: target), length: 0)
        tv.window?.makeFirstResponder(tv)
        tv.setSelectedRange(r)
        tv.scrollRangeToVisible(r)
        return target
    }
}

struct CodeEditor: NSViewRepresentable {
    @Binding var text: String
    var type: UTType
    var size: Double
    var monospaced: Bool
    var showLineNumbers: Bool
    var tabWidth: Int
    var controller: EditorController

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        let tv = scroll.documentView as! NSTextView
        tv.delegate = context.coordinator
        tv.isRichText = false
        tv.allowsUndo = true
        tv.usesFindBar = true
        tv.isIncrementalSearchingEnabled = true
        tv.isAutomaticQuoteSubstitutionEnabled = false
        tv.isAutomaticDashSubstitutionEnabled = false
        tv.isAutomaticTextReplacementEnabled = false
        tv.isAutomaticSpellingCorrectionEnabled = false
        tv.isContinuousSpellCheckingEnabled = false
        tv.drawsBackground = false
        tv.textContainerInset = NSSize(width: 8, height: 10)
        tv.setAccessibilityIdentifier("editor")
        scroll.drawsBackground = false
        tv.string = text
        controller.textView = tv
        context.coordinator.restyle(tv)
        scroll.verticalRulerView = LineRuler(textView: tv)
        scroll.hasVerticalRuler = true
        scroll.rulersVisible = showLineNumbers
        // A new window types into the text, not into a sidebar.
        DispatchQueue.main.async { tv.window?.makeFirstResponder(tv) }
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        let c = context.coordinator
        c.parent = self
        guard let tv = scroll.documentView as? NSTextView else { return }
        controller.textView = tv
        var changed = false
        if tv.string != text {   // undo, revert, iCloud, a Text Tool: one undoable replace
            let full = NSRange(location: 0, length: (tv.string as NSString).length)
            if tv.shouldChangeText(in: full, replacementString: text) {
                tv.textStorage?.replaceCharacters(in: full, with: text)
                tv.didChangeText()
            }
            changed = true
        }
        let key = "\(type.identifier)|\(size)|\(monospaced)|\(tabWidth)|\(UserDefaults.standard.string(forKey: "theme") ?? "")"
        if changed || c.styleKey != key { c.styleKey = key; c.restyle(tv) }
        scroll.rulersVisible = showLineNumbers
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: CodeEditor
        var styleKey = ""
        private var pending: DispatchWorkItem?
        init(_ p: CodeEditor) { parent = p }

        /// Auto-close brackets and quotes in code, before the keystroke lands; a closer before the same one steps over it.
        func textView(_ tv: NSTextView, shouldChangeTextIn range: NSRange, replacementString s: String?) -> Bool {
            guard parent.type.kind == .code, range.length == 0, let s, s.count == 1, let c = s.first, !tv.hasMarkedText() else { return true }
            let ns = tv.string as NSString
            let next = range.location < ns.length ? Character(ns.substring(with: NSRange(location: range.location, length: 1))) : nil
            let prev = range.location > 0 ? Character(ns.substring(with: NSRange(location: range.location - 1, length: 1))) : nil
            if Pairs.stepsOver(c, next: next) { tv.setSelectedRange(NSRange(location: range.location + 1, length: 0)); return false }
            guard let close = Pairs.closer(for: c, prev: prev, next: next) else { return true }
            tv.insertText(String(c) + String(close), replacementRange: range)
            tv.setSelectedRange(NSRange(location: range.location + 1, length: 0))
            return false
        }

        func textDidChange(_ note: Notification) {
            guard let tv = note.object as? NSTextView else { return }
            parent.text = tv.string
            // Colour waits for a 250 ms pause in typing (it costs about 1.3 s per MB).
            pending?.cancel()
            let work = DispatchWorkItem { [weak self, weak tv] in if let tv, !tv.hasMarkedText() { self?.restyle(tv) } }
            pending = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
        }

        func textViewDidChangeSelection(_ note: Notification) {
            guard let tv = note.object as? NSTextView else { return }
            let t = tv.string, at = min(tv.selectedRange().location, t.utf16.count)
            parent.controller.caret = Caret.label(t, upTo: String.Index(utf16Offset: at, in: t))
        }

        func restyle(_ tv: NSTextView) {
            let p = parent, s = tv.string
            let full = NSRange(location: 0, length: (s as NSString).length)
            let base = p.monospaced ? NSFont.monospacedSystemFont(ofSize: p.size, weight: .regular) : NSFont.systemFont(ofSize: p.size)
            let para = NSMutableParagraphStyle()
            para.lineSpacing = p.size * 0.25
            para.tabStops = []
            para.defaultTabInterval = (" " as NSString).size(withAttributes: [.font: base]).width * CGFloat(p.tabWidth)
            let attrs: [NSAttributedString.Key: Any] = [.font: base, .foregroundColor: NSColor.labelColor, .paragraphStyle: para]
            guard let st = tv.textStorage else { return }
            let sel = tv.selectedRanges
            st.beginEditing()
            st.setAttributes(attrs, range: full)
            for span in Highlighter(type: p.type, size: p.size, monospaced: p.monospaced).spans(s) {
                let r = NSRange(span.range, in: s)
                if let c = span.color { st.addAttribute(.foregroundColor, value: NSColor(c), range: r) }
                switch span.face {
                case .italic: st.addAttribute(.font, value: NSFontManager.shared.convert(base, toHaveTrait: .italicFontMask), range: r)
                case .bold: st.addAttribute(.font, value: NSFontManager.shared.convert(base, toHaveTrait: .boldFontMask), range: r)
                case .code: st.addAttribute(.font, value: NSFont.monospacedSystemFont(ofSize: p.size, weight: .regular), range: r)
                case nil: break
                }
            }
            st.endEditing()
            tv.typingAttributes = attrs
            tv.selectedRanges = sel
        }
    }
}
#endif
