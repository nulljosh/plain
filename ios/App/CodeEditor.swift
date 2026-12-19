// iOS editor: a UITextView wrapped for SwiftUI, because a gutter, Go to Line and jump-to-symbol need a
// text view you can ask where a line is. It edits the same String the DocumentGroup owns; TextDocument
// is untouched. Colour comes from Highlighter.spans, drawn as attributes. Find and Replace is the
// system one (UIFindInteraction). The Mac twin is MacCodeEditor.swift.

#if os(iOS)
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Lets SwiftUI ask the wrapped text view to do things: open Find, jump to a line.
final class EditorController: ObservableObject {
    fileprivate weak var textView: UITextView?
    /// "Ln, Col" for the footer, updated as the caret moves.
    @Published var caret = "Ln 1, Col 1"

    func find() { textView?.findInteraction?.presentFindNavigator(showingReplace: true) }

    /// The selected text, or nil when nothing is selected (Agent context).
    var selectedText: String? {
        guard let tv = textView, let r = tv.selectedTextRange, !r.isEmpty else { return nil }
        return tv.text(in: r)
    }

    /// ⌘K's target: the selection, or the caret's line without its newline.
    func inlineTarget() -> InlineTarget? {
        guard let tv = textView else { return nil }
        return InlineEdit.target(in: tv.text ?? "", selected: tv.selectedRange)
    }

    /// The text before and after the caret, for ⌘↩.
    var aroundCaret: (prefix: String, suffix: String)? {
        guard let tv = textView else { return nil }
        let ns = (tv.text ?? "") as NSString, at = tv.selectedRange.location
        return (ns.substring(to: at), ns.substring(from: at))
    }

    /// Replaces `r` with `s` as one undoable edit, only if the text is still `before`.
    func replace(_ r: NSRange, with s: String, ifText before: String) -> Bool {
        guard let tv = textView, tv.text == before else { return false }
        tv.selectedRange = r
        tv.insertText(s)
        return true
    }

    /// Types `s` at the caret, replacing any selection, as one undoable edit (Agent's Insert).
    func insert(_ s: String) { textView?.insertText(s) }

    /// Puts the caret at the start of a 1-based line and scrolls it near the top. Returns the line used.
    @discardableResult
    func goTo(line: Int) -> Int {
        guard let tv = textView else { return line }
        let index = LineIndex(tv.text)
        let target = min(max(line, 1), index.count)
        let range = NSRange(location: index.offset(ofLine: target), length: 0)
        tv.becomeFirstResponder()
        tv.selectedRange = range
        let lm = tv.layoutManager
        lm.ensureLayout(forCharacterRange: NSRange(location: 0, length: min(range.location + 1, (tv.text as NSString).length)))
        let glyph = lm.glyphIndexForCharacter(at: min(range.location, max((tv.text as NSString).length - 1, 0)))
        var y = tv.textContainerInset.top
        if (tv.text as NSString).length > 0, range.location < (tv.text as NSString).length {
            y += lm.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil).minY
        } else {
            y += lm.extraLineFragmentRect.minY
        }
        let maxY = max(tv.contentSize.height - tv.bounds.height + tv.adjustedContentInset.bottom, -tv.adjustedContentInset.top)
        tv.setContentOffset(CGPoint(x: 0, y: min(max(y - 12 - tv.adjustedContentInset.top, -tv.adjustedContentInset.top), maxY)), animated: true)
        return target
    }
}

struct CodeEditor: UIViewRepresentable {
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

    func makeUIView(context: Context) -> EditorContainer {
        let c = EditorContainer()
        let tv = c.textView
        tv.delegate = context.coordinator
        tv.isFindInteractionEnabled = true
        tv.autocorrectionType = .no
        tv.autocapitalizationType = .none
        tv.smartDashesType = .no
        tv.smartQuotesType = .no
        tv.keyboardDismissMode = .interactive
        tv.alwaysBounceVertical = true
        tv.backgroundColor = .clear
        tv.accessibilityIdentifier = "editor"
        tv.inputAccessoryView = KeyRow(textView: tv)
        controller.textView = tv
        tv.text = text
        context.coordinator.restyle(tv, parent: self)
        c.update(lineNumbers: showLineNumbers, lines: LineIndex(text), size: size, monospaced: monospaced)
        return c
    }

    func updateUIView(_ c: EditorContainer, context: Context) {
        context.coordinator.parent = self
        controller.textView = c.textView
        let tv = c.textView
        var changed = false
        if tv.text != text {   // undo, revert, iCloud, a Text Tool
            let sel = tv.selectedRange
            tv.text = text
            tv.selectedRange = NSRange(location: min(sel.location, (text as NSString).length), length: 0)
            changed = true
        }
        let key = "\(type.identifier)|\(size)|\(monospaced)|\(tabWidth)|\(UserDefaults.standard.string(forKey: "theme") ?? "")"
        if changed || context.coordinator.styleKey != key { context.coordinator.styleKey = key; context.coordinator.restyle(tv, parent: self) }
        c.update(lineNumbers: showLineNumbers, lines: LineIndex(text), size: size, monospaced: monospaced)
        tv.layoutManager.showsInvisibleCharacters = UserDefaults.standard.bool(forKey: "showInvisibles")   // TextKit 1 draws them
        c.guideColumn = pageGuide
        tv.spellCheckingType = checkSpelling ? .yes : .no
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: CodeEditor
        var styleKey = ""
        init(_ p: CodeEditor) { parent = p }

        /// Auto-close brackets and quotes in code; typing a closer before the same closer steps over it.
        func textView(_ tv: UITextView, shouldChangeTextIn range: NSRange, replacementText s: String) -> Bool {
            guard parent.type.kind == .code, range.length == 0, s.count == 1, let c = s.first, tv.markedTextRange == nil else { return true }
            let ns = tv.text as NSString
            let next = range.location < ns.length ? Character(ns.substring(with: NSRange(location: range.location, length: 1))) : nil
            let prev = range.location > 0 ? Character(ns.substring(with: NSRange(location: range.location - 1, length: 1))) : nil
            if Pairs.stepsOver(c, next: next) { tv.selectedRange = NSRange(location: range.location + 1, length: 0); return false }
            guard let close = Pairs.closer(for: c, prev: prev, next: next) else { return true }
            tv.insertText(String(c) + String(close))   // one undoable edit, delegate fires textViewDidChange
            tv.selectedRange = NSRange(location: range.location + 1, length: 0)
            return false
        }

        func textViewDidChange(_ tv: UITextView) {
            parent.text = tv.text
            if tv.markedTextRange == nil { restyle(tv, parent: parent) }
            (tv.superview as? EditorContainer)?.update(lineNumbers: parent.showLineNumbers, lines: LineIndex(tv.text), size: parent.size, monospaced: parent.monospaced)
        }

        private var scrolled: DispatchWorkItem?

        func scrollViewDidScroll(_ scrollView: UIScrollView) {
            // A big file colours what comes into view, once scrolling settles.
            if let tv = scrollView as? UITextView, (tv.text as NSString).length > Highlighter.limit {
                scrolled?.cancel()
                let w = DispatchWorkItem { [weak self, weak tv] in if let tv, let self { self.restyle(tv, parent: self.parent) } }
                scrolled = w
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: w)
            }
            guard let c = scrollView.superview as? EditorContainer else { return }
            c.gutter.setNeedsDisplay()
            c.placeLineHighlight()
        }

        func textViewDidChangeSelection(_ tv: UITextView) {
            (tv.superview as? EditorContainer)?.placeLineHighlight()
            let t = tv.text ?? "", at = min(tv.selectedRange.location, t.utf16.count)
            parent.controller.caret = Caret.label(t, upTo: String.Index(utf16Offset: at, in: t))
        }

        /// The characters on screen, from TextKit 1's layout.
        func visibleRange(_ tv: UITextView) -> NSRange {
            let rect = tv.bounds.offsetBy(dx: -tv.textContainerInset.left, dy: -tv.textContainerInset.top)
            let glyphs = tv.layoutManager.glyphRange(forBoundingRect: rect, in: tv.textContainer)
            return tv.layoutManager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
        }

        func restyle(_ tv: UITextView, parent p: CodeEditor) {
            let s = tv.text ?? ""
            let full = NSRange(location: 0, length: (s as NSString).length)
            let para = NSMutableParagraphStyle()
            para.lineSpacing = p.size * (p.lineHeight - 1)
            let base = EditorContainer.font(p.size, monospaced: p.monospaced)
            para.tabStops = []
            para.defaultTabInterval = (" " as NSString).size(withAttributes: [.font: base]).width * CGFloat(p.tabWidth)
            let attrs: [NSAttributedString.Key: Any] = [.font: base, .foregroundColor: UIColor.label, .paragraphStyle: para]
            let sel = tv.selectedRange
            let st = tv.textStorage
            st.beginEditing()
            let region = Highlighter.region(visible: visibleRange(tv), in: s as NSString)
            let sub = (s as NSString).substring(with: region)
            st.setAttributes(attrs, range: region.length == full.length ? full : region)
            for span in Highlighter(type: p.type, size: p.size, monospaced: p.monospaced).spans(sub) {
                var r = NSRange(span.range, in: sub); r.location += region.location
                if let c = span.color { st.addAttribute(.foregroundColor, value: UIColor(c), range: r) }
                switch span.face {
                case .italic: st.addAttribute(.font, value: EditorContainer.trait(base, .traitItalic), range: r)
                case .bold: st.addAttribute(.font, value: EditorContainer.trait(base, .traitBold), range: r)
                case .code: st.addAttribute(.font, value: UIFont.monospacedSystemFont(ofSize: p.size, weight: .regular), range: r)
                case nil: break
                }
            }
            st.endEditing()
            tv.typingAttributes = attrs
            if tv.selectedRange != sel { tv.selectedRange = sel }
        }
    }
}

/// The keys code needs and the iPhone keyboard hides, in a row above it. Typing goes through insertText, so undo works.
final class KeyRow: UIInputView {
    static let keys = ["Tab", "(", ")", "{", "}", "[", "]", "<", ">", "\"", "'", "=", "+", "-", "_", "/", "\\", "|", "#", ":", ";", "`", "$", "&", "*"]
    private weak var textView: UITextView?

    init(textView: UITextView) {
        self.textView = textView
        super.init(frame: CGRect(x: 0, y: 0, width: 320, height: 46), inputViewStyle: .keyboard)
        allowsSelfSizing = false
        let scroll = UIScrollView()
        scroll.showsHorizontalScrollIndicator = false
        scroll.translatesAutoresizingMaskIntoConstraints = false
        addSubview(scroll)
        let row = UIStackView(arrangedSubviews: [icon("arrow.uturn.backward", "Undo") { $0.undoManager?.undo() },
                                                 icon("arrow.uturn.forward", "Redo") { $0.undoManager?.redo() }] + Self.keys.map(button))
        row.spacing = 6
        row.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(row)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: leadingAnchor), scroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            scroll.topAnchor.constraint(equalTo: topAnchor), scroll.bottomAnchor.constraint(equalTo: bottomAnchor),
            row.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 8),
            row.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -8),
            row.topAnchor.constraint(equalTo: scroll.topAnchor, constant: 5),
            row.heightAnchor.constraint(equalToConstant: 36),
        ])
    }
    required init?(coder: NSCoder) { fatalError() }

    /// Undo and redo lead the row, as in Runestone and Drafts: the keyboard has no undo key.
    private func icon(_ symbol: String, _ label: String, _ act: @escaping (UITextView) -> Void) -> UIButton {
        var c = UIButton.Configuration.gray()
        c.image = UIImage(systemName: symbol)
        c.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 12, bottom: 0, trailing: 12)
        let b = UIButton(configuration: c, primaryAction: UIAction { [weak self] _ in if let tv = self?.textView { act(tv) } })
        b.accessibilityLabel = label
        return b
    }

    private func button(_ key: String) -> UIButton {
        var c = UIButton.Configuration.gray()
        c.title = key
        c.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 12, bottom: 0, trailing: 12)
        let b = UIButton(configuration: c, primaryAction: UIAction { [weak self] _ in
            self?.textView?.insertText(key == "Tab" ? "\t" : key)
        })
        b.accessibilityLabel = key == "Tab" ? "Insert tab" : "Insert \(key)"
        return b
    }
}

/// Gutter on the left, text view on the right. The gutter draws from the text view's own layout, so a wrapped
/// line gets one number and the numbers cannot drift from the text.
final class EditorContainer: UIView {
    let textView = UITextView(usingTextLayoutManager: false)
    let gutter = GutterView()
    /// The caret's line, a faint band behind the text. Hidden while a range is selected.
    let lineHighlight = UIView()
    /// The page guide: a hairline at the column set as pageGuide in plain.json (0 = off).
    let guide = UIView()
    var guideColumn = 0 { didSet { if guideColumn != oldValue { setNeedsLayout() } } }
    private var gutterWidth: CGFloat = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        gutter.textView = textView
        lineHighlight.backgroundColor = UIColor.label.withAlphaComponent(0.05)
        lineHighlight.isUserInteractionEnabled = false
        lineHighlight.accessibilityIdentifier = "currentLine"
        addSubview(lineHighlight)
        addSubview(textView)
        addSubview(gutter)
        guide.backgroundColor = .separator
        guide.isUserInteractionEnabled = false
        addSubview(guide)
        gutter.isOpaque = false
        gutter.isUserInteractionEnabled = false
        gutter.accessibilityIdentifier = "lineNumbers"
    }
    required init?(coder: NSCoder) { fatalError() }

    static func font(_ size: Double, monospaced: Bool) -> UIFont {
        monospaced ? .monospacedSystemFont(ofSize: size, weight: .regular) : .systemFont(ofSize: size)
    }
    static func trait(_ f: UIFont, _ t: UIFontDescriptor.SymbolicTraits) -> UIFont {
        f.fontDescriptor.withSymbolicTraits(t).map { UIFont(descriptor: $0, size: f.pointSize) } ?? f
    }

    func update(lineNumbers: Bool, lines: LineIndex, size: Double, monospaced: Bool) {
        gutter.lines = lines
        gutter.baseFont = Self.font(size, monospaced: monospaced)
        gutter.numberFont = .monospacedDigitSystemFont(ofSize: max(9, size * 0.8), weight: .regular)
        gutter.isHidden = !lineNumbers
        let digits = max(2, String(lines.count).count)
        let w = lineNumbers ? ceil(CGFloat(digits) * gutter.numberFont.pointSize * 0.62) + 18 : 0
        if w != gutterWidth { gutterWidth = w; setNeedsLayout() }
        let left: CGFloat = lineNumbers ? 8 : 16
        if textView.textContainerInset.left != left { textView.textContainerInset = UIEdgeInsets(top: 8, left: left, bottom: 8, right: 16) }
        gutter.setNeedsDisplay()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        gutter.frame = CGRect(x: 0, y: 0, width: gutterWidth, height: bounds.height)
        textView.frame = CGRect(x: gutterWidth, y: 0, width: bounds.width - gutterWidth, height: bounds.height)
        gutter.setNeedsDisplay()
        placeLineHighlight()
        let w = ("0" as NSString).size(withAttributes: [.font: UIFont.monospacedSystemFont(ofSize: gutter.baseFont.pointSize, weight: .regular)]).width
        guide.isHidden = guideColumn <= 0
        guide.frame = CGRect(x: gutterWidth + textView.textContainerInset.left + textView.textContainer.lineFragmentPadding + w * CGFloat(guideColumn), y: 0, width: 1, height: bounds.height)
    }

    /// Puts the band over every fragment of the caret's line, so a wrapped line lights up whole.
    func placeLineHighlight() {
        let tv = textView, text = tv.text as NSString
        let sel = tv.selectedRange
        guard sel.length == 0 else { lineHighlight.isHidden = true; return }
        let lm = tv.layoutManager
        let line = text.length == 0 ? NSRange(location: 0, length: 0) : text.lineRange(for: NSRange(location: min(sel.location, text.length), length: 0))
        var rect: CGRect
        if line.length == 0 || line.location >= text.length {
            rect = lm.extraLineFragmentRect
            if rect.isEmpty, text.length > 0 { rect = lm.lineFragmentRect(forGlyphAt: lm.glyphIndexForCharacter(at: text.length - 1), effectiveRange: nil) }
        } else {
            let glyphs = lm.glyphRange(forCharacterRange: line, actualCharacterRange: nil)
            rect = lm.boundingRect(forGlyphRange: glyphs, in: tv.textContainer)
        }
        let y = rect.minY + tv.textContainerInset.top - tv.contentOffset.y
        lineHighlight.frame = CGRect(x: gutterWidth, y: y, width: bounds.width - gutterWidth, height: max(rect.height, 1))
        lineHighlight.isHidden = false
    }
}

final class GutterView: UIView {
    weak var textView: UITextView?
    var lines = LineIndex("")
    var baseFont = UIFont.systemFont(ofSize: 15)
    var numberFont = UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .regular)

    override func draw(_ rect: CGRect) {
        guard let tv = textView, !isHidden else { return }
        UIColor.separator.setFill()
        UIRectFill(CGRect(x: bounds.width - 0.5, y: 0, width: 0.5, height: bounds.height))
        let lm = tv.layoutManager
        let text = tv.text as NSString
        let top = tv.textContainerInset.top - tv.contentOffset.y   // text-container y 0 sits here in gutter space
        let para = NSMutableParagraphStyle(); para.alignment = .right
        let attrs: [NSAttributedString.Key: Any] = [.font: numberFont, .foregroundColor: UIColor.tertiaryLabel]
        func draw(_ n: Int, baseline: CGFloat) {
            ("\(n)" as NSString).draw(in: CGRect(x: 0, y: baseline - numberFont.ascender, width: bounds.width - 8, height: numberFont.lineHeight),
                                      withAttributes: attrs.merging([.paragraphStyle: para]) { $1 })
        }
        let visible = CGRect(x: 0, y: -top, width: tv.bounds.width, height: bounds.height)
        let glyphs = lm.glyphRange(forBoundingRect: visible, in: tv.textContainer)
        lm.enumerateLineFragments(forGlyphRange: glyphs) { rect, _, _, glyphRange, _ in
            let loc = lm.characterIndexForGlyph(at: glyphRange.location)
            guard loc == 0 || text.character(at: loc - 1) == 10 else { return }   // wrapped continuation: no number
            let baseline = top + rect.minY + self.baseFont.ascender
            draw(self.lines.line(at: loc), baseline: baseline)
        }
        let extra = lm.extraLineFragmentRect
        if !extra.isEmpty && extra.maxY + top > 0 && extra.minY + top < bounds.height {
            draw(lines.count, baseline: top + extra.minY + baseFont.ascender)
        }
    }
}
#endif
