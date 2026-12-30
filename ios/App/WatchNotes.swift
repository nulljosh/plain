#if os(iOS)
import Foundation

/// The files you chose to read on the watch, newest first. Nothing goes there unless you send it.
enum WatchNotes {
    static func send(_ text: String, name: String) {
        var notes = UserDefaults.standard.array(forKey: "watchNotes") as? [[String: String]] ?? []
        notes.removeAll { $0["title"] == name }
        notes.insert(["title": name, "detail": String(text.prefix(60)), "body": String(text.prefix(3000))], at: 0)
        notes = Array(notes.prefix(10))
        UserDefaults.standard.set(notes, forKey: "watchNotes")
        WatchLink.shared.send(summary: "", rows: notes)
    }
}
#endif
