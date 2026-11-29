// Colour for code and Markdown. Attributes on the string; the system still draws it.
// ponytail: one keyword list for every language, whole file recoloured per keystroke.
// Per-language grammars and incremental recolour only if a real file lags.

import SwiftUI
import UniformTypeIdentifiers

enum Kind { case text, code, markdown }

extension UTType {
    static let markdown = UTType("net.daringfireball.markdown") ?? .plainText
    var kind: Kind {
        if conforms(to: .markdown) { return .markdown }
        if conforms(to: .sourceCode) || conforms(to: .script) || conforms(to: .json) { return .code }
        return .text
    }
    var hashComments: Bool {
        [UTType.pythonScript, .shellScript, .rubyScript, .perlScript, .yaml].contains { conforms(to: $0) }
    }
}

extension UTType {
    /// What an untitled file looks like so far (issue 23): Markdown, code or text, whichever has more telling lines.
    /// Saved files go by their extension, so a .txt stays plain.
    static func sniff(_ s: String) -> UTType {
        let head = String(s.prefix(4000))
        let md = head.matches(of: markdownHint).count, cd = head.matches(of: codeHint).count
        if cd == 0 && md == 0 { return .plainText }
        return cd > md ? .sourceCode : .markdown
    }
}

private let markdownHint = try! Regex(#"(?m)^(?:#{1,6} |[-*+] |\d+\. |> |```)"#)
private let codeHint = try! Regex(#"(?m)^\s*(?:import |func |def |class |struct |enum |let |var |const |function |fn |#include|package |return\b)|[{};]\s*$"#)

// Language-specific patterns. Keyword list is shared (subset of reserved words across JS/Python/Swift/etc).
private let keywords = try! Regex(#"\b(?:as|async|await|break|case|catch|class|const|continue|def|default|defer|do|elif|else|enum|export|extension|false|fn|for|from|func|function|guard|if|impl|import|in|init|interface|is|let|match|mod|mut|new|nil|none|not|null|or|and|package|private|protocol|pub|public|return|self|static|struct|super|switch|this|throw|throws|true|try|type|typealias|use|var|void|where|while|yield)\b"#)
private let numbers  = try! Regex(#"\b(?:0x[\da-fA-F]+|0b[01]+|0o[0-7]+|\d+\.?\d*(?:[eE][-+]?\d+)?)\b"#)
private let strings  = try! Regex(#""(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*'|`[^`\n]*`|"""[\s\S]*?"""|'''[\s\S]*?'''"#)
private let slashComments = try! Regex(#"//[^\n]*|/\*[\s\S]*?\*/"#)
private let poundComments = try! Regex(#"#[^\n]*"#)

private let heading  = try! Regex(#"(?m)^#{1,6} .*$"#)
private let bold     = try! Regex(#"\*\*[^*\n]+\*\*|__[^_\n]+__"#)
// The trailing negative lookaheads keep italic from also matching inside bold:
// `(?!\*)` stops `*text*` from firing on the second `*` of `**text**`, and
// `(?!\w)` stops `_text_` from firing inside `snake_case_word`.
private let italic   = try! Regex(#"\*[^*\n]+\*(?!\*)|_[^_\n]+_(?!\w)"#)
private let code     = try! Regex(#"```[\s\S]*?```|`[^`\n]+`"#)
private let link     = try! Regex(#"\[[^\]\n]*\]\([^)\n]*\)"#)
private let marker   = try! Regex(#"(?m)^\s*(?:[-*+]|\d+\.|>) "#)

/// How a span is drawn on top of the base font.
enum Face { case italic, bold, code }

/// One coloured or styled stretch of the text. Later spans win over earlier ones where they overlap.
struct Span {
    var range: Range<String.Index>
    var color: Color?
    var face: Face?
}

struct Highlighter {
    var type: UTType
    var size: Double
    var monospaced: Bool

    /// The pass shared by the SwiftUI string (Mac) and the UITextView (iOS). Plain text has none.
    /// Above this size a file is coloured by region (see `region`); highlighting costs about 1.3 s per MB (measured 2026-11-29).
    static let limit = 300_000

    /// Big files keep colour (3.3, #33): above `limit` UTF-16 units only the lines around what's on screen are
    /// coloured, `margin` either side, widened to whole lines. Below the limit it is the whole text.
    // ponytail: a block comment or fence that opens above the region isn't seen; colour is per-region, not per-file.
    static func region(visible: NSRange, in s: NSString, margin: Int = 20_000) -> NSRange {
        guard s.length > limit else { return NSRange(location: 0, length: s.length) }
        let lo = max(0, visible.location - margin), hi = min(s.length, NSMaxRange(visible) + margin)
        return s.lineRange(for: NSRange(location: lo, length: hi - lo))
    }

    func spans(_ s: String) -> [Span] {
        guard s.utf8.count <= Self.limit else { return [] }
        var out: [Span] = []
        func paint(_ r: some RegexComponent, _ color: Color? = nil, _ face: Face? = nil) {
            for m in s.matches(of: r) { out.append(Span(range: m.range, color: color, face: face)) }
        }
        switch type.kind {
        case .code:
            paint(keywords, Config.color("keywordColor"))
            paint(numbers, Config.color("numberColor"))
            paint(strings, Config.color("stringColor"))
            paint(type.hashComments ? poundComments : slashComments, Config.color("commentColor"))
        case .text: break
        case .markdown:
            paint(marker, Config.color("linkColor"))
            paint(link, Config.color("linkColor"))
            paint(italic, nil, .italic)
            paint(bold, nil, .bold)
            paint(heading, nil, .bold)
            paint(code, Config.color("commentColor"), .code)
        }
        return out
    }

    func apply(_ a: inout AttributedString) {
        if type.kind == .text { return }   // plain text: never touch attributes
        let base = Font.system(size: size, design: monospaced ? .monospaced : .default)
        a.font = base
        a.foregroundColor = nil
        let s = String(a.characters)
        for span in spans(s) {
            guard let range = Range(NSRange(span.range, in: s), in: a) else { continue }
            if let c = span.color { a[range].foregroundColor = c }
            switch span.face {
            case .italic: a[range].font = base.italic()
            case .bold: a[range].font = base.bold()
            case .code: a[range].font = .system(size: size, design: .monospaced)
            case nil: break
            }
        }
    }
}
