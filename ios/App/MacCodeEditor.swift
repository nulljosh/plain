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
    var lineHeight: Double
    var pageGuide: Int
    var checkSpelling: Bool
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
        context.coordinator.band.wantsLayer = true
        context.coordinator.band.layer?.backgroundColor = NSColor.labelColor.withAlphaComponent(0.05).cgColor   // neutral, as on iOS; the system accent could be pink
        tv.addSubview(context.coordinator.band)
        let inv = context.coordinator.invisibles
        inv.textView = tv
        inv.frame = tv.bounds
        inv.autoresizingMask = [.width, .height]
        tv.addSubview(inv)
        scroll.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(context.coordinator, selector: #selector(Coordinator.didScroll(_:)),
                                               name: NSView.boundsDidChangeNotification, object: scroll.contentView)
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
        c.invisibles.invisibles = UserDefaults.standard.bool(forKey: "showInvisibles")
        c.invisibles.guideColumn = pageGuide
        if tv.isContinuousSpellCheckingEnabled != checkSpelling { tv.isContinuousSpellCheckingEnabled = checkSpelling }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: CodeEditor
        var styleKey = ""
        /// A faint band across the caret's line (3.1), like Runestone and CotEditor. A subview, so it scrolls with the text.
        let band = NSView()
        let invisibles = InvisiblesView()
        private var pending: DispatchWorkItem?

        /// Puts the band on the caret's line; hidden while there is a selection.
        func placeBand(_ tv: NSTextView) {
            guard tv.selectedRange().length == 0, let tlm = tv.textLayoutManager, let tcm = tlm.textContentManager,
                  let loc = tcm.location(tcm.documentRange.location, offsetBy: min(tv.selectedRange().location, (tv.string as NSString).length))
            else { band.isHidden = true; return }
            let frag = tlm.textLayoutFragment(for: loc)
            var y = frag?.layoutFragmentFrame.minY ?? 0, h = frag?.layoutFragmentFrame.height ?? (tv.font?.pointSize ?? 15) * 1.25
            if frag == nil, let last = tlm.textLayoutFragment(for: tcm.documentRange.endLocation) { y = last.layoutFragmentFrame.maxY; h = last.layoutFragmentFrame.height }
            band.frame = NSRect(x: 0, y: tv.textContainerOrigin.y + y, width: tv.bounds.width, height: h)
            band.isHidden = false
        }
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
            invisibles.needsDisplay = true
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
            placeBand(tv)
            tv.enclosingScrollView?.verticalRulerView?.needsDisplay = true   // bold the caret's line number
        }

        /// The characters on screen, from TextKit 2's viewport.
        func visibleRange(_ tv: NSTextView) -> NSRange {
            guard let tlm = tv.textLayoutManager, let tcm = tlm.textContentManager, let vr = tlm.textViewportLayoutController.viewportRange
            else { return NSRange(location: 0, length: 0) }
            let a = tcm.offset(from: tcm.documentRange.location, to: vr.location), b = tcm.offset(from: tcm.documentRange.location, to: vr.endLocation)
            return NSRange(location: a, length: max(0, b - a))
        }

        /// A big file colours what comes into view, once scrolling settles.
        @objc func didScroll(_ note: Notification) {
            guard let tv = (note.object as? NSClipView)?.documentView as? NSTextView, (tv.string as NSString).length > Highlighter.limit else { return }
            scrolled?.cancel()
            let w = DispatchWorkItem { [weak self, weak tv] in if let tv { self?.restyle(tv) } }
            scrolled = w
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: w)
        }
        private var scrolled: DispatchWorkItem?

        func restyle(_ tv: NSTextView) {
            let p = parent, s = tv.string
            let full = NSRange(location: 0, length: (s as NSString).length)
            let base = p.monospaced ? NSFont.monospacedSystemFont(ofSize: p.size, weight: .regular) : NSFont.systemFont(ofSize: p.size)
            let para = NSMutableParagraphStyle()
            para.lineSpacing = p.size * (p.lineHeight - 1)
            para.tabStops = []
            para.defaultTabInterval = (" " as NSString).size(withAttributes: [.font: base]).width * CGFloat(p.tabWidth)
            let attrs: [NSAttributedString.Key: Any] = [.font: base, .foregroundColor: NSColor.labelColor, .paragraphStyle: para]
            guard let st = tv.textStorage else { return }
            let sel = tv.selectedRanges
            st.beginEditing()
            let region = Highlighter.region(visible: visibleRange(tv), in: s as NSString)
            let sub = (s as NSString).substring(with: region)
            st.setAttributes(attrs, range: region.length == full.length ? full : region)
            for span in Highlighter(type: p.type, size: p.size, monospaced: p.monospaced).spans(sub) {
                var r = NSRange(span.range, in: sub); r.location += region.location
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
            placeBand(tv)
        }
    }
}
#endif

#if os(macOS)
/// Invisibles (· for a space, → for a tab, ¬ at a line end) and the page guide, drawn over the visible lines only.
/// TextKit 2 has no built-in invisibles; this reads glyph positions from the layout fragments on screen.
final class InvisiblesView: NSView {
    weak var textView: NSTextView?
    var invisibles = false { didSet { if invisibles != oldValue { needsDisplay = true } } }
    var guideColumn = 0 { didSet { if guideColumn != oldValue { needsDisplay = true } } }
    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }   // never steals clicks from the text

    override func draw(_ dirty: NSRect) {
        guard let tv = textView, let tlm = tv.textLayoutManager, let tcm = tlm.textContentManager else { return }
        let origin = tv.textContainerOrigin, size = tv.font?.pointSize ?? 15
        if guideColumn > 0 {
            let w = ("0" as NSString).size(withAttributes: [.font: NSFont.monospacedSystemFont(ofSize: size, weight: .regular)]).width
            let x = origin.x + (tv.textContainer?.lineFragmentPadding ?? 5) + w * CGFloat(guideColumn)
            NSColor.separatorColor.setFill()
            NSRect(x: x, y: dirty.minY, width: 1, height: dirty.height).fill()
        }
        guard invisibles else { return }
        let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: size * 0.8), .foregroundColor: NSColor.tertiaryLabelColor]
        let start = tlm.textViewportLayoutController.viewportRange?.location ?? tcm.documentRange.location
        tlm.enumerateTextLayoutFragments(from: start, options: [.ensuresLayout]) { frag in
            let f = frag.layoutFragmentFrame
            if f.minY + origin.y > dirty.maxY { return false }
            guard f.maxY + origin.y >= dirty.minY, let para = frag.textElement as? NSTextParagraph else { return true }
            let text = para.attributedString.string as NSString
            for line in frag.textLineFragments {
                let r = line.characterRange
                for i in r.location..<(r.location + r.length) {
                    let c = text.character(at: i)
                    let mark: String? = c == 0x20 ? "·" : c == 0x09 ? "→" : (c == 0x0A || c == 0x0D) ? "¬" : nil
                    guard let mark else { continue }
                    let p = line.locationForCharacter(at: i)
                    (mark as NSString).draw(at: NSPoint(x: origin.x + f.minX + line.typographicBounds.minX + p.x,
                                                        y: origin.y + f.minY + line.typographicBounds.minY + 1), withAttributes: attrs)
                }
            }
            return true
        }
    }
}
#endif
