// plain edit <file>: Plain in the terminal. Arrows move, typing inserts, ^S saves, ^Q quits (twice if unsaved).
// The status bar is the app's footer: name, Edited/Saved, and the same Stats count.
// ponytail: whole-screen redraw per key, no undo, no search, no soft wrap (long lines scroll sideways). Add if needed.

import Foundation

enum TUI {
    static func edit(_ path: String) -> Never {
        var lines: [[Character]] = ((try? String(contentsOfFile: path, encoding: .utf8)) ?? "")
            .replacingOccurrences(of: "\r\n", with: "\n").split(separator: "\n", omittingEmptySubsequences: false).map { Array($0) }
        if lines.count > 1 && lines.last!.isEmpty { lines.removeLast() }   // the trailing newline is not a line
        if lines.isEmpty { lines = [[]] }
        var row = 0, col = 0, top = 0, left = 0, dirty = false, quitArmed = false, note = ""
        let name = (path as NSString).lastPathComponent

        var old = termios(); tcgetattr(0, &old)
        var raw = old; cfmakeraw(&raw); tcsetattr(0, TCSAFLUSH, &raw)
        func out(_ s: String) { FileHandle.standardOutput.write(s.data(using: .utf8)!) }
        func done(_ code: Int32) -> Never { out("\u{1b}[?1049l"); tcsetattr(0, TCSAFLUSH, &old); exit(code) }
        out("\u{1b}[?1049h")

        func size() -> (Int, Int) { var w = winsize(); _ = ioctl(1, TIOCGWINSZ, &w); return (max(Int(w.ws_row), 3), max(Int(w.ws_col), 20)) }
        func text() -> String { lines.map { String($0) }.joined(separator: "\n") + "\n" }
        func draw() {
            let (h, w) = size(), body = h - 1
            if row < top { top = row } else if row >= top + body { top = row - body + 1 }
            if col < left { left = col } else if col >= left + w { left = col - w + 1 }
            var s = "\u{1b}[?25l\u{1b}[H"
            for y in 0..<body {
                let i = top + y
                if i < lines.count { s += String(lines[i].dropFirst(left).prefix(w)) } else { s += "\u{1b}[2m~\u{1b}[22m" }
                s += "\u{1b}[K\r\n"
            }
            let st = Stats(text()).summary
            var bar = " \(name) — \(dirty ? "Edited" : "Saved")" + (note.isEmpty ? "" : "  \(note)")
            let right = "\(st)  ^S save  ^Q quit "
            bar = String(bar.prefix(max(0, w - right.count)))
            bar += String(repeating: " ", count: max(0, w - bar.count - right.count)) + right
            s += "\u{1b}[7m" + String(bar.prefix(w)) + "\u{1b}[27m"
            s += "\u{1b}[\(row - top + 1);\(col - left + 1)H\u{1b}[?25h"
            out(s)
        }
        func byte() -> UInt8? { var b: UInt8 = 0; return read(0, &b, 1) == 1 ? b : nil }

        while true {
            draw()
            guard let b = byte() else { done(0) }
            if b != 17 { quitArmed = false }
            note = ""
            switch b {
            case 17:   // ^Q
                if dirty && !quitArmed { quitArmed = true; note = "Unsaved. ^Q again to quit." } else { done(0) }
            case 19:   // ^S
                do { try text().write(toFile: path, atomically: true, encoding: .utf8); dirty = false; note = "Saved" }
                catch { note = "Can't save: \(error.localizedDescription)" }
            case 13, 10:
                let rest = Array(lines[row][col...]); lines[row].removeSubrange(col...)
                lines.insert(rest, at: row + 1); row += 1; col = 0; dirty = true
            case 127, 8:
                if col > 0 { lines[row].remove(at: col - 1); col -= 1; dirty = true }
                else if row > 0 { col = lines[row - 1].count; lines[row - 1] += lines.remove(at: row); row -= 1; dirty = true }
            case 9:
                lines[row].insert(contentsOf: "    ", at: col); col += 4; dirty = true
            case 27:   // arrows: ESC [ A/B/C/D
                guard byte() == 91, let k = byte() else { break }
                switch k {
                case 65: if row > 0 { row -= 1 }
                case 66: if row < lines.count - 1 { row += 1 }
                case 67: if col < lines[row].count { col += 1 } else if row < lines.count - 1 { row += 1; col = 0 }
                case 68: if col > 0 { col -= 1 } else if row > 0 { row -= 1; col = lines[row].count }
                default: break
                }
                col = min(col, lines[row].count)
            case 32...126, 0xC0...0xF7:
                var bytes = [b]
                let more = b >= 0xF0 ? 3 : b >= 0xE0 ? 2 : b >= 0xC0 ? 1 : 0
                for _ in 0..<more { if let c = byte() { bytes.append(c) } }
                for ch in String(decoding: bytes, as: UTF8.self) { lines[row].insert(ch, at: col); col += 1 }
                dirty = true
            default: break
            }
        }
    }
}
