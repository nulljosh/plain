#if os(macOS)
import AppKit
import SwiftUI

/// Line numbers beside the Mac editor (MacCodeEditor.swift), read from the text view's TextKit 2 layout.
final class LineRuler: NSRulerView {
    private var lines = LineIndex("")

    init(textView: NSTextView) {
        super.init(scrollView: textView.enclosingScrollView, orientation: .verticalRuler)
        clientView = textView
        textView.enclosingScrollView?.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(refresh), name: NSText.didChangeNotification, object: textView)
        NotificationCenter.default.addObserver(self, selector: #selector(redraw), name: NSView.boundsDidChangeNotification,
                                               object: textView.enclosingScrollView?.contentView)
        refresh()
    }
    required init(coder: NSCoder) { fatalError() }

    @objc func refresh() {
        guard let tv = clientView as? NSTextView else { return }
        lines = LineIndex(tv.string)
        ruleThickness = CGFloat(max(2, String(lines.count).count)) * 8 + 18
        needsDisplay = true
    }
    @objc func redraw() { needsDisplay = true }

    // The stock ruler paints a light grey strip; this one stays on the editor's own background with a hairline edge.
    override var isOpaque: Bool { false }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.clear.set()
        dirtyRect.fill(using: .copy)
        NSColor.separatorColor.setFill()
        NSRect(x: bounds.maxX - 1, y: dirtyRect.minY, width: 1, height: dirtyRect.height).fill()
        drawHashMarksAndLabels(in: dirtyRect)
    }

    override func drawHashMarksAndLabels(in rect: NSRect) {
        guard let tv = clientView as? NSTextView, let tlm = tv.textLayoutManager, let tcm = tlm.textContentManager else { return }
        let size = max(9, (tv.font?.pointSize ?? 13) * 0.8)
        let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.monospacedDigitSystemFont(ofSize: size, weight: .medium),
                                                    .foregroundColor: NSColor.labelColor.withAlphaComponent(0.65)]
        let current: [NSAttributedString.Key: Any] = [.font: NSFont.monospacedDigitSystemFont(ofSize: size, weight: .bold),
                                                      .foregroundColor: NSColor.labelColor]
        let caretLine = lines.line(at: tv.selectedRange().location)
        let top = convert(NSPoint(x: 0, y: tv.textContainerOrigin.y), from: tv).y
        let start = tlm.textViewportLayoutController.viewportRange?.location ?? tcm.documentRange.location
        // One layout fragment is one paragraph, so one number; a wrapped line keeps a single number at its top.
        tlm.enumerateTextLayoutFragments(from: start, options: [.ensuresLayout]) { frag in
            let y = top + frag.layoutFragmentFrame.minY
            if y > self.bounds.maxY { return false }
            let n = self.lines.line(at: tcm.offset(from: tcm.documentRange.location, to: frag.rangeInElement.location))
            let label = "\(n)" as NSString, style = n == caretLine ? current : attrs
            let box = label.size(withAttributes: style)
            let lineHeight = frag.textLineFragments.first?.typographicBounds.height ?? box.height
            label.draw(at: NSPoint(x: self.ruleThickness - box.width - 8, y: y + (lineHeight - box.height) / 2), withAttributes: style)
            return true
        }
    }
}
#endif
