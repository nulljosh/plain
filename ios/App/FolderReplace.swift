// ⇧⌘H: Replace in Folder (3.4). Every changed line is previewed first, then each file changes in one step.
// A file that moved on since its preview is skipped, never overwritten. The text part is plain Swift, tested on any platform.

import SwiftUI

enum FolderReplace {
    struct Change: Identifiable, Hashable {
        let path: String, line: Int, before: String, after: String
        var id: String { "\(path):\(line)" }
    }
    /// One file's changes, and the exact text they were worked out from.
    struct Plan: Identifiable {
        let path: String, source: String, changes: [Change]
        var id: String { path }
    }
    /// A file that was changed, so Undo can put it back.
    struct Done { let url: URL, old: String, new: String }

    /// Lines are numbered as Find in Folder numbers them. Line endings are left out of the range, so they never change.
    private static func eachLine(_ s: NSString, _ body: (Int, NSRange) -> Void) {
        var at = 0, n = 0
        while at < s.length {
            var end = 0, contentsEnd = 0
            s.getLineStart(nil, end: &end, contentsEnd: &contentsEnd, for: NSRange(location: at, length: 0))
            n += 1
            body(n, NSRange(location: at, length: contentsEnd - at))
            at = end
        }
    }

    /// Every line `query` would change, case-insensitive like the search. With `regex`, `with` may use $1 and friends.
    static func changes(in source: String, replacing query: String, with: String, regex: Bool, path: String = "") -> [Change] {
        let pattern = regex ? query : NSRegularExpression.escapedPattern(for: query)
        guard !query.isEmpty, let re = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return [] }
        let template = regex ? with : NSRegularExpression.escapedTemplate(for: with)
        let s = source as NSString
        var out: [Change] = []
        eachLine(s) { n, r in
            let line = s.substring(with: r)
            let new = re.stringByReplacingMatches(in: line, range: NSRange(location: 0, length: r.length), withTemplate: template)
            if !same(line, new) { out.append(Change(path: path, line: n, before: line, after: new)) }
        }
        return out
    }

    /// `source` with these changes made and everything else left byte for byte.
    static func apply(_ changes: [Change], to source: String) -> String {
        let s = source as NSString, out = NSMutableString(string: source)
        let after = Dictionary(changes.map { ($0.line, $0.after) }, uniquingKeysWith: { a, _ in a })
        var edits: [(NSRange, String)] = []
        eachLine(s) { n, r in if let new = after[n] { edits.append((r, new)) } }
        for (r, new) in edits.reversed() { out.replaceCharacters(in: r, with: new) }
        return out as String
    }

    /// Byte equality: Swift's == calls é and e + accent the same.
    static func same(_ a: String, _ b: String) -> Bool { a.utf8.elementsEqual(b.utf8) }

    private static let bom = Data([0xef, 0xbb, 0xbf])

    /// UTF-8 text under 2 MB, the same files Find in Folder reads. Nil for anything else.
    static func read(_ url: URL) -> String? {
        guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size < 2_000_000,
              let data = try? Data(contentsOf: url) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// Swaps `old` for `new` on disk, keeping a byte order mark. False if the file no longer holds `old` or can't be written.
    static func swap(_ url: URL, from old: String, to new: String) -> Bool {
        let url = url.resolvingSymlinksInPath()   // an atomic write would turn a link into a file
        guard let data = try? Data(contentsOf: url) else { return false }
        let mark = data.starts(with: bom) ? bom : Data()
        guard data.dropFirst(mark.count).elementsEqual(old.utf8) else { return false }
        return (try? (mark + Data(new.utf8)).write(to: url, options: .atomic)) != nil
    }

    /// Plans for every file that would change, up to `limit` lines; `more` says the limit cut it short.
    /// `open` holds the live text of files open in a window, by path, so unsaved edits count.
    static func plan(_ query: String, with: String, regex: Bool, in root: URL, files: [String], open: [String: String] = [:],
                     limit: Int = 2000) -> (plans: [Plan], more: Bool) {
        var plans: [Plan] = [], total = 0
        for path in files {
            guard let text = open[path] ?? read(root.appendingPathComponent(path)) else { continue }
            let found = changes(in: text, replacing: query, with: with, regex: regex, path: path)
            if found.isEmpty { continue }
            if total > 0, total + found.count > limit { return (plans, true) }
            total += found.count
            plans.append(Plan(path: path, source: text, changes: found))
        }
        return (plans, false)
    }
}

#if os(macOS)
extension FolderReplace {
    /// The last replace, kept while the app runs so it can be undone after the sheet closes.
    @MainActor static var last: [Done] = []

    @MainActor private static func document(for url: URL) -> NSDocument? {
        let key = Workspace.key(url)
        return NSDocumentController.shared.documents.first { $0.fileURL.map(Workspace.key) == key }
    }

    /// The editor showing an open document, even in a tab behind another one.
    @MainActor private static func textView(of doc: NSDocument) -> NSTextView? {
        func find(_ v: NSView) -> NSTextView? {
            if let tv = v as? NSTextView, tv.delegate is CodeEditor.Coordinator { return tv }
            for s in v.subviews { if let hit = find(s) { return hit } }
            return nil
        }
        for w in doc.windowControllers { if let v = w.window?.contentView, let hit = find(v) { return hit } }
        return nil
    }

    /// Live text of the files open in windows, keyed the way Workspace.files lists them.
    @MainActor static func openTexts(in root: URL, files: [String]) -> [String: String] {
        var byKey: [String: String] = [:]
        for doc in NSDocumentController.shared.documents {
            if let url = doc.fileURL, let tv = textView(of: doc) { byKey[Workspace.key(url)] = tv.string }
        }
        guard !byKey.isEmpty else { return [:] }
        return files.reduce(into: [:]) { out, path in out[path] = byKey[Workspace.key(root.appendingPathComponent(path))] }
    }

    /// An open file changes in its window, as one ⌘Z; any other file changes on disk.
    @MainActor static func put(_ url: URL, from old: String, to new: String) -> Bool {
        guard let doc = document(for: url) else { return swap(url, from: old, to: new) }
        guard let tv = textView(of: doc), same(tv.string, old) else { return false }
        let full = NSRange(location: 0, length: (old as NSString).length)
        guard tv.shouldChangeText(in: full, replacementString: new) else { return false }
        tv.breakUndoCoalescing()
        tv.textStorage?.replaceCharacters(in: full, with: new)
        tv.didChangeText()
        return true
    }

    /// Makes the ticked changes. Returns the paths it had to leave alone.
    @MainActor static func run(_ plans: [Plan], skipping off: Set<String>, in root: URL) -> [String] {
        var done: [Done] = [], left: [String] = []
        for p in plans {
            let on = p.changes.filter { !off.contains($0.id) }
            if on.isEmpty { continue }
            let url = root.appendingPathComponent(p.path), new = apply(on, to: p.source)
            if put(url, from: p.source, to: new) { done.append(Done(url: url, old: p.source, new: new)) } else { left.append(p.path) }
        }
        if !done.isEmpty { last = done }
        return left
    }

    /// Puts the last replace back, except in files edited since. Returns how many files were left alone.
    @MainActor static func undo() -> Int {
        let left = last.filter { !put($0.url, from: $0.new, to: $0.old) }
        last = []
        return left.count
    }
}

struct FolderReplaceSheet: View {
    let near: URL?
    @AppStorage("filesFolder") private var folderPath = ""
    @AppStorage("findRegex") private var regex = false
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool
    @State private var query = ""
    @State private var with = ""
    @State private var plans: [FolderReplace.Plan] = []
    @State private var off: Set<String> = []      // unticked changes
    @State private var more = false
    @State private var working = false
    @State private var note = ""
    @State private var canUndo = !FolderReplace.last.isEmpty

    private var count: Int { plans.reduce(0) { $0 + $1.changes.count } - off.count }
    private var fileCount: Int { plans.filter { p in p.changes.contains { !off.contains($0.id) } }.count }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                HStack {
                    Toggle(".*", isOn: $regex).toggleStyle(.button).controlSize(.small).help("Regular expression")
                    TextField(regex ? "Find in folder (regex)" : "Find in folder", text: $query)
                        .focused($focused).onSubmit(preview)
                    if working { ProgressView().controlSize(.small) }
                }
                TextField(regex ? "Replace with ($1 for a group)" : "Replace with", text: $with).onSubmit(preview)
            }
            .textFieldStyle(.roundedBorder)
            .padding(12)
            Divider()
            if Workspace.folder == nil {
                VStack(spacing: 8) {
                    Text("Pick a folder to search").foregroundStyle(.secondary)
                    Button("Open Folder…") { Workspace.pick(near: near) }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if plans.isEmpty {
                Text(note.isEmpty ? "Return shows every change before anything is written" : note)
                    .foregroundStyle(.secondary).multilineTextAlignment(.center).padding()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(plans) { plan in
                        Section {
                            ForEach(plan.changes) { row($0) }
                        } header: {
                            Toggle(isOn: file(plan)) { Text(plan.path).lineLimit(1).truncationMode(.middle) }
                                .toggleStyle(.checkbox)
                        }
                    }
                }
                .listStyle(.plain)
            }
            Divider()
            HStack {
                if canUndo { Button("Undo Last Replace", action: undo).keyboardShortcut("z", modifiers: [.command, .option]).help("Undo last replace (⌥⌘Z)") }
                if more { Text("First 2,000 lines. Run it again for the rest.").font(.caption).foregroundStyle(.secondary) }
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                if plans.isEmpty {
                    Button("Preview", action: preview).disabled(query.isEmpty || working)
                } else {
                    Button("Replace \(count) \(count == 1 ? "Line" : "Lines") in \(fileCount) \(fileCount == 1 ? "File" : "Files")", action: replace)
                        .keyboardShortcut(.return, modifiers: .command)
                        .disabled(count == 0 || working)
                }
            }
            .padding(12)
        }
        .frame(width: 680, height: 480)
        .onAppear { focused = true }
        // What is listed is always what the fields say: any edit drops the old preview.
        .onChange(of: query) { clear() }
        .onChange(of: with) { clear() }
        .onChange(of: regex) { clear() }
        .onChange(of: folderPath) { clear() }
    }

    private func row(_ c: FolderReplace.Change) -> some View {
        Toggle(isOn: Binding(get: { !off.contains(c.id) }, set: { on in if on { off.remove(c.id) } else { off.insert(c.id) } })) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(c.line)").font(.caption).monospacedDigit().foregroundStyle(.secondary).frame(minWidth: 32, alignment: .trailing)
                VStack(alignment: .leading, spacing: 2) {
                    Text(short(c.before)).strikethrough().foregroundStyle(.secondary).lineLimit(1)
                    Text(c.after.isEmpty ? "(empty line)" : short(c.after)).lineLimit(1)
                }
            }
        }
        .toggleStyle(.checkbox)
        .accessibilityLabel("Line \(c.line), \(short(c.before)) becomes \(short(c.after))")
    }

    private func short(_ s: String) -> String { String(s.trimmingCharacters(in: .whitespaces).prefix(160)) }

    private func file(_ p: FolderReplace.Plan) -> Binding<Bool> {
        Binding(get: { p.changes.contains { !off.contains($0.id) } },
                set: { on in for c in p.changes { if on { off.remove(c.id) } else { off.insert(c.id) } } })
    }

    private func clear() { plans = []; off = []; more = false; note = "" }

    private func preview() {
        guard let root = Workspace.folder, !query.isEmpty, !working else { return }
        if regex && !FolderSearch.validRegex(query) { note = "Invalid pattern"; return }
        let (q, w, r) = (query, with, regex)
        working = true
        Task {
            let files = await Task.detached { Workspace.files(in: root) }.value
            let open = FolderReplace.openTexts(in: root, files: files)
            let found = await Task.detached { FolderReplace.plan(q, with: w, regex: r, in: root, files: files, open: open) }.value
            working = false
            guard q == query, w == with, r == regex, root == Workspace.folder else { return }   // the fields moved on
            (plans, more, off) = (found.plans, found.more, [])
            note = found.plans.isEmpty ? "Nothing to change for \u{201C}\(q)\u{201D}" : ""
        }
    }

    private func replace() {
        guard let root = Workspace.folder else { return }
        let files = fileCount
        let left = FolderReplace.run(plans, skipping: off, in: root)
        clear()
        note = "Changed \(files - left.count) \(files - left.count == 1 ? "file" : "files")."
        if !left.isEmpty { note += "\nLeft alone, because they changed since the preview or can't be written:\n" + left.prefix(8).joined(separator: "\n") }
        canUndo = !FolderReplace.last.isEmpty
    }

    private func undo() {
        let left = FolderReplace.undo()
        clear()
        note = left == 0 ? "The last replace is undone." : "Undone, except \(left) \(left == 1 ? "file" : "files") edited since."
        canUndo = false
    }
}
#endif
