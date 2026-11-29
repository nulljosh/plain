// Mac sidebar: the files in a folder you pick. Click one to open it in its own tab.
// The app is sandboxed, so it can read only what the user chose in an Open panel: the old version ran
// `git ls-files` from the process's working directory, which is "/" for an app opened from Finder, so the
// list was always empty. Now the panel starts next to the open file and the grant covers the whole folder.
// The pick is saved as a security-scoped bookmark, so the folder comes back after a relaunch.

import SwiftUI
import Foundation

/// The Files sidebar as a tree: folders first, then files, each in Finder order.
struct FileNode: Identifiable, Hashable {
    let name: String, path: String
    var children: [FileNode]?   // nil for a file
    var id: String { path }
}

enum FileTree {
    static func build(_ paths: [String], prefix: String = "") -> [FileNode] {
        var files: [FileNode] = [], dirs: [String: [String]] = [:]
        for p in paths {
            if let i = p.firstIndex(of: "/") { dirs[String(p[..<i]), default: []].append(String(p[p.index(after: i)...])) }
            else { files.append(FileNode(name: p, path: prefix + p, children: nil)) }
        }
        let folders = dirs.map { FileNode(name: $0.key, path: prefix + $0.key, children: build($0.value, prefix: prefix + $0.key + "/")) }
        let finder = { (a: FileNode, b: FileNode) in a.name.localizedStandardCompare(b.name) == .orderedAscending }
        return folders.sorted(by: finder) + files.sorted(by: finder)
    }
}

#if os(macOS)
extension Notification.Name { static let plainGoToLine = Notification.Name("plainGoToLine") }

enum Workspace {
    /// The picked folder, shared by every window. Nil until one is picked, or if it was moved or deleted.
    static var folder: URL? {
        _ = restored
        guard let path = UserDefaults.standard.string(forKey: "filesFolder"),
              FileManager.default.isReadableFile(atPath: path) else { return nil }
        return URL(fileURLWithPath: path)
    }

    /// Once per launch: reopen the bookmarked folder so the sandbox lets us read it again.
    // ponytail: access is held for the app's lifetime, never stopped; fine for one folder.
    private static let restored: Void = {
        let d = UserDefaults.standard
        guard let data = d.data(forKey: "filesBookmark") else { return }
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: data, options: .withSecurityScope, bookmarkDataIsStale: &stale),
              url.startAccessingSecurityScopedResource() else { return }
        d.set(url.path, forKey: "filesFolder")   // the folder may have moved; the bookmark follows it
        if stale { remember(url) }
    }()

    /// Saves the folder's bookmark and puts it first in File > Open Recent Folder (five kept).
    private static func remember(_ url: URL) {
        let d = UserDefaults.standard
        guard let data = try? url.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil) else { return }
        d.set(data, forKey: "filesBookmark")
        let paths = Array(([url.path] + recentFolders.filter { $0 != url.path }).prefix(5))
        var marks = (d.dictionary(forKey: "recentBookmarks") as? [String: Data] ?? [:]).filter { paths.contains($0.key) }
        marks[url.path] = data
        d.set(marks, forKey: "recentBookmarks")
        d.set(paths.joined(separator: "\n"), forKey: "recentFolders")
    }

    /// Recently picked folders, newest first.
    static var recentFolders: [String] {
        (UserDefaults.standard.string(forKey: "recentFolders") ?? "").split(separator: "\n").map(String.init)
    }

    /// Makes a recent folder the Files folder again through its bookmark. Drops it if it is gone.
    static func reopen(_ path: String) {
        let d = UserDefaults.standard
        var stale = false
        guard let data = (d.dictionary(forKey: "recentBookmarks") as? [String: Data])?[path],
              let url = try? URL(resolvingBookmarkData: data, options: .withSecurityScope, bookmarkDataIsStale: &stale),
              url.startAccessingSecurityScopedResource() else {
            d.set(recentFolders.filter { $0 != path }.joined(separator: "\n"), forKey: "recentFolders")
            return
        }
        remember(url)
        d.set(url.path, forKey: "filesFolder")
        d.set(true, forKey: "showFiles")
    }

    /// Every file under `root`, relative paths, sorted. Skips hidden files, packages and build output.
    // ponytail: capped at 5000 files, no live updates; reopen the folder to rescan.
    static func files(in root: URL) -> [String] {
        let base = root.resolvingSymlinksInPath().path + "/"
        let skip: Set<String> = ["node_modules", "build", "DerivedData", ".build", "Pods"]
        guard let walk = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.isDirectoryKey],
                                                        options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { return [] }
        var out: [String] = []
        for case let url as URL in walk {
            if skip.contains(url.lastPathComponent) { walk.skipDescendants(); continue }
            if (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true { continue }
            let path = url.resolvingSymlinksInPath().path
            out.append(path.hasPrefix(base) ? String(path.dropFirst(base.count)) : url.lastPathComponent)
            if out.count >= 5000 { break }
        }
        return out.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    /// Open panel for a folder, starting next to `near`. The pick is shared through the "filesFolder" default.
    static func pick(near: URL?) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.prompt = "Open"
        panel.directoryURL = folder ?? near?.deletingLastPathComponent()
        guard panel.runModal() == .OK, let url = panel.url else { return }
        remember(url)
        UserDefaults.standard.set(url.path, forKey: "filesFolder")
        UserDefaults.standard.set(true, forKey: "showFiles")   // picked from the menu: show what was picked
    }

    /// Opens a path relative to the folder in its own tab, with the caret on `line` (1-based) when given.
    /// A window that is already open jumps on the notification; a new one picks the line up as it appears.
    static func open(_ path: String, line: Int? = nil) {
        guard let root = folder else { return }
        let url = root.appendingPathComponent(path)
        if let line { pendingLine[key(url)] = line }
        NSDocumentController.shared.openDocument(withContentsOf: url, display: true) { _, _, _ in
            if let line { NotificationCenter.default.post(name: .plainGoToLine, object: key(url), userInfo: ["line": line]) }
        }
    }

    /// Line to jump to once a window for that file exists, keyed by resolved path.
    static var pendingLine: [String: Int] = [:]
    static func key(_ url: URL) -> String { url.resolvingSymlinksInPath().standardizedFileURL.path }
}

struct FileListView: View {
    /// The open file, so the Open panel starts in its folder.
    let near: URL?
    @AppStorage("filesFolder") private var folderPath = ""
    @State private var tree: [FileNode] = []

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(folderPath.isEmpty ? "Files" : (folderPath as NSString).lastPathComponent)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                Button(action: pick) { Image(systemName: "folder") }
                    .buttonStyle(.borderless)
                    .help("Open Folder…")
            }
            .padding(8)
            .background(.bar)

            if Workspace.folder == nil {
                VStack(spacing: 8) {
                    Text("No folder open").font(.caption).foregroundStyle(.secondary)
                    Button("Open Folder…", action: pick).controlSize(.small)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                // Not a List: a List takes first responder from the editor, so a new window typed into the
                // sidebar instead of the text (QA 2026-11-30). OutlineGroup in a ScrollView isn't focusable.
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        OutlineGroup(tree, children: \.children) { node in
                            if node.children == nil {
                                FileRow(path: node.path, action: { Workspace.open(node.path) })
                            } else {
                                Label(node.name, systemImage: "folder").font(.caption).lineLimit(1).padding(4)
                            }
                        }
                    }
                    .padding(.horizontal, 6).padding(.vertical, 4)
                }
            }
        }
        .frame(minWidth: 140, maxWidth: 280)
        .onAppear(perform: load)
        .onChange(of: folderPath) { load() }
    }

    private func load() {
        tree = FileTree.build(Workspace.folder.map(Workspace.files(in:)) ?? [])
    }

    private func pick() {
        Workspace.pick(near: near)
        load()   // same folder picked again: rescan
    }
}

private struct FileRow: View {
    let path: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: iconName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(path.split(separator: "/").last.map(String.init) ?? path)
                    .lineLimit(1)
                    .font(.caption)
                Spacer()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(path)
    }

    private var iconName: String {
        switch (path as NSString).pathExtension {
        case "swift": return "s.square"
        case "py": return "p.square"
        case "js", "ts": return "j.square"
        case "json": return "curlybraces"
        case "md": return "doc.text"
        default: return "doc"
        }
    }
}
#endif
