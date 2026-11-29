// Mac sidebar: the files in a folder you pick. Click one to open it in its own tab.
// The app is sandboxed, so it can read only what the user chose in an Open panel: the old version ran
// `git ls-files` from the process's working directory, which is "/" for an app opened from Finder, so the
// list was always empty. Now the panel starts next to the open file and the grant covers the whole folder.
// ponytail: the grant lasts until the app quits; save a security-scoped bookmark if people want it remembered.

import SwiftUI
import Foundation

#if os(macOS)
enum Workspace {
    /// The picked folder, shared by every window. Nil after a relaunch (the grant is gone) until picked again.
    static var folder: URL? {
        guard let path = UserDefaults.standard.string(forKey: "filesFolder"),
              FileManager.default.isReadableFile(atPath: path) else { return nil }
        return URL(fileURLWithPath: path)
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
        UserDefaults.standard.set(url.path, forKey: "filesFolder")
    }

    /// Opens a path relative to the folder in its own tab.
    static func open(_ path: String) {
        guard let root = folder else { return }
        NSDocumentController.shared.openDocument(withContentsOf: root.appendingPathComponent(path), display: true) { _, _, _ in }
    }
}

struct FileListView: View {
    /// The open file, so the Open panel starts in its folder.
    let near: URL?
    @AppStorage("filesFolder") private var folderPath = ""
    @State private var files: [String] = []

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
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(files, id: \.self) { file in
                            FileRow(path: file, action: { Workspace.open(file) })
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 4)
                }
            }
        }
        .frame(minWidth: 120, maxWidth: 240)
        .onAppear(perform: load)
        .onChange(of: folderPath) { load() }
    }

    private func load() {
        files = Workspace.folder.map(Workspace.files(in:)) ?? []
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
