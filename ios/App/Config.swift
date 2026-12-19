// Settings are a text file, like Sublime. Plain opens it on an empty launch (Mac) and applies it
// whenever it is saved. Keys mirror the UserDefaults the views already read.
// ponytail: apply on save and on activate; no file watcher. Add one if edits from outside lag.

import SwiftUI

enum Config {
    static let defaults: [String: Any] = [
        "fontSize": 15.0, "lineHeight": 1.25, "tabWidth": 4.0, "pageGuide": 0.0, "monospaced": false, "checkSpelling": false, "model": "qwen2.5-coder:1.5b-base",
        "formatOnSave": false, "keywordColor": "#1660E8", "stringColor": "#34C759", "numberColor": "#FF9500",
        "commentColor": "#8E8E93", "linkColor": "#007AFF",
    ]

    /// Spaces per tab, 1 to 16. Unset or nonsense means 4.
    static var tabWidth: Int {
        let w = UserDefaults.standard.double(forKey: "tabWidth")
        return w >= 1 && w <= 16 ? Int(w) : 4
    }

    /// Line height as a multiple of the text size, 1 to 3. Unset or nonsense means 1.25.
    static var lineHeight: Double {
        let h = UserDefaults.standard.double(forKey: "lineHeight")
        return h >= 1 && h <= 3 ? h : 1.25
    }

    /// "#RRGGBB" from the config, falling back to the default.
    static func color(_ key: String) -> Color {
        parse(UserDefaults.standard.string(forKey: key)) ?? parse(defaults[key] as? String) ?? .primary   // bad hex: default
    }
    private static func parse(_ hex: String?) -> Color? {
        guard let hex, hex.count == 7, hex.hasPrefix("#"), let v = UInt32(hex.dropFirst(), radix: 16) else { return nil }
        return Color(red: Double(v >> 16 & 0xff) / 255, green: Double(v >> 8 & 0xff) / 255, blue: Double(v & 0xff) / 255)
    }

    static var url: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Plain")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let u = dir.appendingPathComponent("plain.json")
        // A new file gets every default; an older one gets the settings added since, keeping the user's values.
        // A file that isn't valid JSON (mid-edit) is left alone.
        var merged = defaults
        if let d = try? Data(contentsOf: u) {
            guard let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
                  !Set(defaults.keys).isSubset(of: o.keys) else { return u }
            merged.merge(o) { _, mine in mine }
        }
        try? JSONSerialization.data(withJSONObject: merged, options: [.prettyPrinted, .sortedKeys]).write(to: u)
        return u
    }

    /// Apply if `text` is our config (a JSON object with at least one known key). Returns whether it was.
    @discardableResult
    static func apply(_ text: String) -> Bool {
        guard let o = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any],
              !Set(o.keys).isDisjoint(with: defaults.keys) else { return false }
        for (k, v) in o where defaults[k] != nil {
            // Only take a value of the same shape as the default; a string where a number goes is ignored.
            switch (defaults[k], v) {
            case (is Double, let n as NSNumber): UserDefaults.standard.set(n.doubleValue, forKey: k)
            case (is Bool, let b as Bool): UserDefaults.standard.set(b, forKey: k)
            case (is String, let s as String): UserDefaults.standard.set(s, forKey: k)
            default: continue
            }
        }
        return true
    }

    static func load() { apply((try? String(contentsOf: url, encoding: .utf8)) ?? "") }
}

/// A named set of the five code colours. Picking one writes them into plain.json, so the file stays the truth.
/// They keep to brand/BRAND.md: cool greys and blues, green allowed; no pink, red, purple or teal.
struct Theme: Identifiable {
    let name: String
    let colors: [String: String]
    var id: String { name }
}

extension Config {
    static let themes: [Theme] = [
        Theme(name: "Plain", colors: ["keywordColor": "#1660E8", "stringColor": "#34C759", "numberColor": "#FF9500", "commentColor": "#8E8E93", "linkColor": "#007AFF"]),
        Theme(name: "Graphite", colors: ["keywordColor": "#5B6270", "stringColor": "#7D8590", "numberColor": "#6E7681", "commentColor": "#A1A7AE", "linkColor": "#4A5260"]),
        Theme(name: "Ocean", colors: ["keywordColor": "#0A84FF", "stringColor": "#5AC8FA", "numberColor": "#3D8BFF", "commentColor": "#8E8E93", "linkColor": "#409CFF"]),
        Theme(name: "Slate", colors: ["keywordColor": "#3D8BFF", "stringColor": "#8FA3BF", "numberColor": "#6B7C93", "commentColor": "#9AA0A8", "linkColor": "#5A9CFF"]),
        Theme(name: "Forest", colors: ["keywordColor": "#248A3D", "stringColor": "#7DA03A", "numberColor": "#A2845E", "commentColor": "#8E8E93", "linkColor": "#30A46C"]),
    ]

    /// Sets the colours now and writes them into plain.json. A file that isn't valid JSON (mid-edit) is left alone.
    static func applyTheme(_ name: String) {
        guard let t = themes.first(where: { $0.name == name }) else { return }
        set(t.colors)
    }

    /// A menu changed a setting. Both places take it: plain.json is read again at every launch, so a value kept
    /// only in UserDefaults would go back to the old one.
    static func set(_ values: [String: Any]) {
        for (k, v) in values { UserDefaults.standard.set(v, forKey: k) }
        let u = url
        guard let old = (try? Data(contentsOf: u)).flatMap({ try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }) else { return }
        try? JSONSerialization.data(withJSONObject: old.merging(values) { $1 }, options: [.prettyPrinted, .sortedKeys]).write(to: u)
    }

    static func resize(to size: Double) { set(["fontSize": min(40, max(9, size))]) }
}

extension Binding {
    /// The same setting, written to plain.json as well when a menu changes it.
    func kept(as key: String) -> Binding { Binding(get: { wrappedValue }, set: { Config.set([key: $0]) }) }
}

/// Line spacing, the page guide and spell check: the same three rows in the View menu on iPhone and the Text menu on the Mac.
struct WritingSettings: View {
    @AppStorage("lineHeight") private var lineHeight = 1.25
    @AppStorage("pageGuide") private var pageGuide = 0.0
    @AppStorage("checkSpelling") private var checkSpelling = false

    var body: some View {
        Picker(selection: $lineHeight.kept(as: "lineHeight")) {
            Text("Tight").tag(1.1); Text("Normal").tag(1.25); Text("Loose").tag(1.5)
        } label: { Label("Line Spacing", systemImage: "arrow.up.and.down.text.horizontal") }
            .pickerStyle(.menu)
        Picker(selection: $pageGuide.kept(as: "pageGuide")) {
            Text("Off").tag(0.0)
            ForEach([80.0, 100.0, 120.0], id: \.self) { Text("Column \(Int($0))").tag($0) }
        } label: { Label("Page Guide", systemImage: "ruler") }
            .pickerStyle(.menu)
        Toggle(isOn: $checkSpelling.kept(as: "checkSpelling")) { Label("Check Spelling", systemImage: "textformat.abc.dottedunderline") }
    }
}
