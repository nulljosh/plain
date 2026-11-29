// ⇧⌘F: search the text of every file in the Files folder (Mac). Click a hit to open that file at that line.
// The line matcher is plain Swift so the tests run it on any platform.

import SwiftUI

enum FolderSearch {
    struct Hit: Identifiable, Hashable {
        let path: String, line: Int, text: String
        var id: String { "\(path):\(line)" }
    }

    /// 1-based lines of `text` containing `query`, case-insensitive, trimmed and cut to 160 characters.
    /// True when `query` is a usable regular expression (Find in Folder shows "Invalid pattern" otherwise).
    static func validRegex(_ query: String) -> Bool { (try? NSRegularExpression(pattern: query)) != nil }

    /// With `regex`, `query` is a regular expression (case-insensitive); an invalid one matches nothing.
    static func lines(in text: String, matching query: String, regex: Bool = false, path: String = "", limit: Int = 20) -> [Hit] {
        if regex && !validRegex(query) { return [] }
        let options: String.CompareOptions = regex ? [.regularExpression, .caseInsensitive] : .caseInsensitive
        guard !query.isEmpty else { return [] }
        var out: [Hit] = [], n = 0
        text.enumerateLines { line, stop in
            n += 1
            if line.range(of: query, options: options) != nil {
                out.append(Hit(path: path, line: n, text: String(line.trimmingCharacters(in: .whitespaces).prefix(160))))
                if out.count >= limit { stop = true }
            }
        }
        return out
    }

    /// Every hit under `root`. Skips files over 2 MB and anything that isn't UTF-8 text.
    // ponytail: reads files one by one on a background task, 20 hits per file, 500 total; index if folders get huge.
    static func search(_ query: String, regex: Bool = false, in root: URL, files: [String]) -> [Hit] {
        var out: [Hit] = []
        for path in files {
            let url = root.appendingPathComponent(path)
            guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size < 2_000_000,
                  let text = try? String(contentsOf: url, encoding: .utf8) else { continue }
            out += lines(in: text, matching: query, regex: regex, path: path)
            if out.count >= 500 { break }
        }
        return out
    }
}

#if os(macOS)
struct FolderSearchSheet: View {
    let near: URL?
    @AppStorage("filesFolder") private var folderPath = ""
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @AppStorage("findRegex") private var regex = false
    @FocusState private var focused: Bool
    @State private var hits: [FolderSearch.Hit] = []
    @State private var searching = false
    @State private var searched = ""

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Toggle(".*", isOn: $regex)
                    .toggleStyle(.button).controlSize(.small)
                    .help("Regular expression")
                TextField(regex ? "Find in folder (regex)" : "Find in folder", text: $query)
                    .focused($focused)
                    .textFieldStyle(.plain)
                    .font(.title3)
                    .onSubmit(run)
                if searching { ProgressView().controlSize(.small) }
            }
            .padding(12)
            Divider()
            if Workspace.folder == nil {
                VStack(spacing: 8) {
                    Text("Pick a folder to search").foregroundStyle(.secondary)
                    Button("Open Folder…") { Workspace.pick(near: near) }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if hits.isEmpty {
                Text(searched.isEmpty ? "Type, then Return" : regex && !FolderSearch.validRegex(searched) ? "Invalid pattern" : "No matches for \u{201C}\(searched)\u{201D}")
                    .foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(hits) { hit in
                    Button { dismiss(); Workspace.open(hit.path, line: hit.line) } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(hit.text).lineLimit(1)
                            Text("\(hit.path):\(hit.line)").font(.caption).foregroundStyle(.secondary)
                                .lineLimit(1).truncationMode(.middle)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .listStyle(.plain)
            }
        }
        .frame(width: 620, height: 420)
        .onExitCommand { dismiss() }
        .onAppear { focused = true }   // type straight away (QA 2026-11-29: Find in Folder dropped keystrokes)
    }

    private func run() {
        guard let root = Workspace.folder, !query.isEmpty, !searching else { return }
        let q = query
        searching = true
        Task {
            let r = regex
            let found = await Task.detached { FolderSearch.search(q, regex: r, in: root, files: Workspace.files(in: root)) }.value
            hits = found; searched = q; searching = false
        }
    }
}
#endif
