import SwiftUI

#if os(macOS)
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) { Welcome.showIfNeeded() }
    // Empty launch opens the settings file instead of Untitled (after the first-launch welcome, which offers Open).
    func applicationShouldOpenUntitledFile(_ sender: NSApplication) -> Bool {
        guard Welcome.seen else { return false }
        NSDocumentController.shared.openDocument(withContentsOf: Config.url, display: true) { _, _, _ in }
        return false
    }
    func applicationDidBecomeActive(_ notification: Notification) { Config.load() }
    // The red X on the last window quits, as Joshua expects (issue 26), instead of leaving an app with no window.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
#endif

@main
struct PlainApp: App {
    #if os(macOS)
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate
    #endif
    init() {
        Config.load()
        #if os(iOS)
        NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { Welcome.presentIfNeeded() }
        }
        #endif
    }

    var body: some Scene {
        // DocumentGroup: File menu, Open Recent, tabs, autosave, undo. No code for any of it.
        DocumentGroup(newDocument: TextDocument()) { file in
            EditorView(document: file.$document, fileURL: file.fileURL)
        }
        .defaultSize(width: 1000, height: 640)
        #if os(macOS)
        .commands { TextCommands() }
        #endif
    }
}

#if os(macOS)
/// Open Folder (⌃⌘O) in File; text size, font and format-on-save in Text, so the toolbar keeps three buttons.
struct TextCommands: Commands {
    @AppStorage("fontSize") private var fontSize = 15.0
    @AppStorage("monospaced") private var monospaced = false
    @AppStorage("formatOnSave") private var formatOnSave = false
    @AppStorage("tabWidth") private var tabWidth = 4.0
    @AppStorage("theme") private var theme = "Plain"
    @AppStorage("recentFolders") private var recentFolders = ""   // newline-separated, newest first; Workspace writes it
    private var recent: [String] { recentFolders.split(separator: "\n").map(String.init) }

    var body: some Commands {
        CommandGroup(after: .newItem) {
            Button("Open Folder…") { Workspace.pick(near: NSDocumentController.shared.currentDocument?.fileURL) }
                .keyboardShortcut("o", modifiers: [.control, .command])
            Menu("Open Recent Folder") {
                ForEach(recent, id: \.self) { path in
                    Button((path as NSString).lastPathComponent) { Workspace.reopen(path) }
                }
            }
            .disabled(recent.isEmpty)
        }
        CommandMenu("Text") {
            Button("Bigger") { Config.resize(to: fontSize + 1) }.keyboardShortcut("=", modifiers: .command)
            Button("Smaller") { Config.resize(to: fontSize - 1) }.keyboardShortcut("-", modifiers: .command)
            Button("Actual Size") { Config.resize(to: 15) }.keyboardShortcut("0", modifiers: .command)
            Divider()
            Toggle("Monospaced", isOn: $monospaced.kept(as: "monospaced")).keyboardShortcut("m", modifiers: [.command, .shift])
            Toggle("Format on Save", isOn: $formatOnSave.kept(as: "formatOnSave"))
            Picker("Tab Width", selection: $tabWidth.kept(as: "tabWidth")) {
                ForEach([2.0, 4.0, 8.0], id: \.self) { Text("\(Int($0)) Spaces").tag($0) }
            }
            WritingSettings()
            Divider()
            Picker("Theme", selection: Binding(get: { theme }, set: { theme = $0; Config.applyTheme($0) })) {
                ForEach(Config.themes) { Text($0.name).tag($0.name) }
            }
        }
    }
}
#endif
