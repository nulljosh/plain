// The editor's footer: notices, encoding and line endings, caret position and counts. Split from EditorView.swift.

import SwiftUI

extension EditorView {
    var caretLabel: String {
        #if os(iOS)
        controller.caret
        #else
        guard case .insertionPoint(let i) = selection.indices(in: text) else { return "" }
        let s = document.text, n = text.characters.distance(from: text.startIndex, to: i)
        return Caret.label(s, upTo: s.index(s.startIndex, offsetBy: min(n, s.count)))
        #endif
    }

    var footer: some View {
        HStack {
            if let notice { Text(notice).foregroundStyle(.red).lineLimit(1) }
            else if type.kind != .text && document.text.utf8.count > Highlighter.limit { Text("Large file: no colour").foregroundStyle(.secondary) }
            Spacer()
            formatMenu
            Text(caretLabel).monospacedDigit().foregroundStyle(.secondary)
            Text(Stats(document.text).summary).monospacedDigit().foregroundStyle(.secondary)
        }
            .font(.footnote)
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .background(.bar)
    }

    /// What the file is on disk, and the place to change it.
    var formatMenu: some View {
        Menu("\(document.encoding.rawValue) · \(document.lineEnding.title)") {
            Picker("Encoding", selection: $document.encoding) {
                ForEach(TextEncoding.allCases) { Text($0.rawValue).tag($0).disabled(!document.text.canBeConverted(to: $0.encoding)) }
            }
            .pickerStyle(.inline)
            Picker("Line Endings", selection: $document.lineEnding) {
                ForEach(LineEnding.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.inline)
        }
        .fixedSize()
        .accessibilityIdentifier("formatMenu")
    }
}
