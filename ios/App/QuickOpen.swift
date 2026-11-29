// ⌘P: type part of a filename, Return opens the best match from the Files folder (Mac).
// The ranking is plain Swift so the tests run it on any platform.

import SwiftUI

enum QuickOpen {
    /// Paths whose letters contain `query` in order, best first: a filename that starts with it, then one that
    /// contains it, then any in-order match; shorter paths win ties. Case-insensitive. Empty query keeps the order.
    // ponytail: subsequence match, no scoring of gaps; swap for a real fuzzy scorer if big repos rank badly.
    static func rank(_ query: String, in paths: [String], limit: Int = 50) -> [String] {
        let q = query.lowercased().filter { !$0.isWhitespace }
        guard !q.isEmpty else { return Array(paths.prefix(limit)) }
        func tier(_ path: String) -> Int? {
            let p = path.lowercased(), name = p.split(separator: "/").last.map(String.init) ?? p
            if name.hasPrefix(q) { return 0 }
            if name.contains(q) { return 1 }
            if p.contains(q) { return 2 }
            var it = q.makeIterator(), c = it.next()
            for ch in p where ch == c { c = it.next(); if c == nil { return 3 } }
            return nil
        }
        var hits: [(path: String, tier: Int)] = []
        for p in paths { if let t = tier(p) { hits.append((p, t)) } }
        hits.sort { a, b in a.tier != b.tier ? a.tier < b.tier : a.path.count < b.path.count }
        return hits.prefix(limit).map { $0.path }
    }
}

#if os(macOS)
struct QuickOpenSheet: View {
    let near: URL?
    @AppStorage("filesFolder") private var folderPath = ""
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @FocusState private var focused: Bool
    @State private var files: [String] = []

    private var hits: [String] { QuickOpen.rank(query, in: files) }

    var body: some View {
        VStack(spacing: 0) {
            TextField("Open file by name", text: $query)
                .focused($focused)
                .textFieldStyle(.plain)
                .font(.title3)
                .padding(12)
                .onSubmit { if let first = hits.first { open(first) } }
            Divider()
            if Workspace.folder == nil {
                VStack(spacing: 8) {
                    Text("Pick a folder to search").foregroundStyle(.secondary)
                    Button("Open Folder…") { Workspace.pick(near: near) }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if hits.isEmpty {
                Text("No matches").foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(hits, id: \.self) { path in
                    Button { open(path) } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text((path as NSString).lastPathComponent)
                            Text(path).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .listStyle(.plain)
            }
        }
        .frame(width: 520, height: 360)
        .onAppear(perform: load)
        .onChange(of: folderPath) { load() }
        .onExitCommand { dismiss() }
        .onAppear { focused = true }   // type straight away (QA 2026-11-29: Find in Folder dropped keystrokes)
    }

    private func load() { files = Workspace.folder.map(Workspace.files(in:)) ?? [] }

    private func open(_ path: String) {
        dismiss()
        Workspace.open(path)
    }
}
#endif
