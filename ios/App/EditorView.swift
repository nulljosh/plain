import SwiftUI
import UniformTypeIdentifiers

struct EditorView: View {
    @Binding var document: TextDocument
    @AppStorage("monospaced") private var monospaced = false
    @AppStorage("fontSize") private var fontSize = 15.0
    @AppStorage("formatOnSave") private var formatOnSave = false
    @AppStorage("theme") private var theme = "Plain"   // picking one recolours open files
    @State private var completing = false
    @State var notice: String?
    @State var inlineTarget: InlineTarget?   // ⌘K bar (InlineAI.swift)
    @State var inlinePrompt = ""
    @State var inlineWorking = false
    @State private var previewing = false
    @State private var outlining = false
    @State private var goingToLine = false
    @State private var lineInput = ""
    @AppStorage("showLineNumbers") private var showLineNumbers = true   // on, like Runestone and Textastic
    @AppStorage("showInvisibles") private var showInvisibles = false
    /// Never saved yet: colour follows what the text looks like (issue 23).
    private let untitled: Bool
    /// Where the file lives; the Files sidebar opens its folder picker there.
    private let fileURL: URL?
    #if os(macOS)
    // Files sidebar and the Agent/Output/Terminal panel start hidden (issue 25): ⌃⌘S and ⌘J.
    @AppStorage("showFiles") private var showFiles = false
    // Both start hidden in every window; ⌘J and ⇧⌘K open them.
    @State private var showPanel = false
    @State private var showAgent = false
    @State private var quickOpening = false
    @State private var searchingFolder = false
    @State private var replacingInFolder = false
    #endif
    @AppStorage("tabWidth") private var tabWidth = 4.0
    @AppStorage("lineHeight") private var lineHeight = 1.25
    @AppStorage("pageGuide") private var pageGuide = 0.0
    @AppStorage("checkSpelling") private var checkSpelling = false
    @StateObject var controller = EditorController()   // the wrapped text view, on both platforms
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var chatting = false
    #endif

    /// The type colour and tools go by: the file's own, or a guess while it is untitled plain text.
    var type: UTType { untitled && document.type.kind == .text ? .sniff(document.text) : document.type }

    init(document: Binding<TextDocument>, fileURL: URL? = nil) {
        _document = document
        self.fileURL = fileURL
        self.untitled = fileURL == nil
    }

    var body: some View {
        #if os(macOS)
        HSplitView {
            if showFiles { FileListView(near: fileURL) }
            macosContent
        }
        // AI on the right (tall and narrow suits a chat), Output and Terminal under the code (wide lines).
        .inspector(isPresented: $showAgent) {
            ChatView(document: $document, selection: { controller.selectedText }, insert: { controller.insert($0) })
                .inspectorColumnWidth(min: 260, ideal: 340, max: 520)
        }
        .background { panelShortcuts }
        .sheet(isPresented: $quickOpening) { QuickOpenSheet(near: fileURL) }
        .sheet(isPresented: $searchingFolder) { FolderSearchSheet(near: fileURL) }
        .sheet(isPresented: $replacingInFolder) { FolderReplaceSheet(near: fileURL) }
        .onAppear { goToPendingLine() }
        .onReceive(NotificationCenter.default.publisher(for: .plainGoToLine)) { note in
            guard let url = fileURL, note.object as? String == Workspace.key(url) else { return }
            goToPendingLine()
        }
        #else
        editorPane
        #endif
    }

    private var macosContent: some View {
        VStack(spacing: 0) {
            editorPane
            #if os(macOS)
            if showPanel {
                Divider()
                TabView {
                    OutputPane(document: $document)
                        .tabItem { Label("Output", systemImage: "square.and.pencil") }
                    TerminalPane()
                        .tabItem { Label("Terminal", systemImage: "terminal") }
                }
                .frame(minHeight: 100, maxHeight: 250)
            }
            #else
            EmptyView()
            #endif
        }
    }

    #if os(iOS)
    private var editorPane: some View {
        VStack(spacing: 0) {
            inlineBar
            Group {
                if previewing && sizeClass == .regular {
                    HStack(spacing: 0) { codeEditor; Divider(); preview }
                } else if previewing {
                    preview
                } else {
                    codeEditor
                }
            }
            footer
        }
        .toolbar { toolbar }
        .background { keyboardShortcuts }
        .sheet(isPresented: $chatting) {
            NavigationStack {
                ChatView(document: $document, selection: { controller.selectedText },
                         insert: { controller.insert($0); chatting = false })
                    .navigationTitle("AI")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { chatting = false } } }
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $outlining) {
            OutlineSheet(items: Outline.items(in: document.text, kind: type.kind)) { jump(to: $0) }
        }
        .alert("Go to Line", isPresented: $goingToLine) {
            TextField("1 to \(LineIndex(document.text).count)", text: $lineInput).keyboardType(.numberPad)
            Button("Go") { goToLine() }
            Button("Cancel", role: .cancel) {}
        }
    }

    /// iPad keyboard commands. Invisible buttons, because a shortcut inside a closed iOS menu is not registered.
    private var keyboardShortcuts: some View {
        Group {
            Button("Go to Line") { lineInput = ""; goingToLine = true }.keyboardShortcut("l", modifiers: .command)
            Button("Outline") { outlining = true }.keyboardShortcut("o", modifiers: [.command, .shift])
            Button("Markdown Preview") { previewing.toggle() }.keyboardShortcut("p", modifiers: [.command, .shift])
            Button("Line Numbers") { showLineNumbers.toggle() }.keyboardShortcut("n", modifiers: [.command, .shift])
            Button("Agent") { chatting = true }.keyboardShortcut("k", modifiers: [.command, .shift])
            Button("Edit with AI") { startInline() }.keyboardShortcut("k", modifiers: .command)
            Button("Bigger") { Config.resize(to: fontSize + 1) }.keyboardShortcut("=", modifiers: .command)
            Button("Smaller") { Config.resize(to: fontSize - 1) }.keyboardShortcut("-", modifiers: .command)
            Button("Actual Size") { Config.resize(to: 15) }.keyboardShortcut("0", modifiers: .command)
            Button("Monospaced") { Config.set(["monospaced": !monospaced]) }.keyboardShortcut("m", modifiers: [.command, .shift])
        }
        .opacity(0)
        .accessibilityHidden(true)
    }

    private func jump(to line: Int) {
        if sizeClass != .regular { previewing = false }   // side by side keeps the preview; a phone swaps back to the editor
        // The editor may only just have reappeared; give it a beat to exist.
        Task { try? await Task.sleep(for: .milliseconds(120)); controller.goTo(line: line) }
    }
    #else
    private var editorPane: some View {
        VStack(spacing: 0) {
            inlineBar
            Group {
                if previewing { HSplitView { codeEditor; preview } } else { codeEditor }
            }
            footer
        }
        .toolbar { toolbar }
        .sheet(isPresented: $outlining) {
            OutlineSheet(items: Outline.items(in: document.text, kind: type.kind)) { jump(to: $0) }
                .frame(minWidth: 360, minHeight: 420)
        }
        .alert("Go to Line", isPresented: $goingToLine) {
            TextField("1 to \(LineIndex(document.text).count)", text: $lineInput)
            Button("Go") { goToLine() }
            Button("Cancel", role: .cancel) {}
        }
    }

    /// ⌃⌘S, ⌘J, ⇧⌘K (AI), ⌘P (quick open), ⇧⌘F (find in folder), ⇧⌘H (replace in folder) and ⌘↩ . Invisible buttons, so the shortcut works without opening a menu and fires once.
    private var panelShortcuts: some View {
        Group {
            Button("Files") { showFiles.toggle() }.keyboardShortcut("s", modifiers: [.control, .command])
            Button("Panel") { showPanel.toggle() }.keyboardShortcut("j", modifiers: .command)
            Button("AI") { showAgent.toggle() }.keyboardShortcut("k", modifiers: [.command, .shift])
            Button("Complete") { complete() }.keyboardShortcut(.return, modifiers: .command)
            Button("Quick Open") { quickOpening = true }.keyboardShortcut("p", modifiers: .command)
            Button("Find in Folder") { searchingFolder = true }.keyboardShortcut("f", modifiers: [.command, .shift])
            Button("Replace in Folder") { replacingInFolder = true }.keyboardShortcut("h", modifiers: [.command, .shift])
            Button("Edit with AI") { startInline() }.keyboardShortcut("k", modifiers: .command)
        }
        .opacity(0)
        .accessibilityHidden(true)
    }

    /// A Find in Folder hit asked for a line in this file: take it, once.
    private func goToPendingLine() {
        guard let url = fileURL, let line = Workspace.pendingLine.removeValue(forKey: Workspace.key(url)) else { return }
        // The text view may only just exist; give it a beat, as the iOS jump does.
        Task { try? await Task.sleep(for: .milliseconds(150)); jump(to: line) }
    }

    private func jump(to line: Int) { controller.goTo(line: line) }
    #endif

    private var preview: some View { MarkdownPreviewView(text: document.text, size: fontSize) }

    private var codeEditor: some View {
        CodeEditor(text: $document.text, type: type, size: fontSize, monospaced: monospaced,
                   showLineNumbers: showLineNumbers, tabWidth: Config.tabWidth, lineHeight: Config.lineHeight,
                   pageGuide: Int(pageGuide), checkSpelling: checkSpelling, controller: controller)
            .id("\(tabWidth) \(lineHeight)")   // a width or spacing change restyles through a fresh view; the text lives in the document
    }

    private func goToLine() {
        defer { lineInput = "" }
        guard let n = LineIndex.parse(lineInput) else { notice = "Not a line number"; clearNotice(); return }
        jump(to: n)
    }

    // Ask the AI model (AI Settings) to write at the cursor. Inserts at wherever the cursor is when the answer arrives.
    private func complete() {
        guard !completing, let around = controller.aroundCaret else { return }
        completing = true
        Task {
            defer { completing = false }
            do {
                controller.insert(try await LLM.fill(prefix: around.prefix, suffix: around.suffix, ext: type.preferredFilenameExtension ?? "txt"))
            } catch {
                notice = error.localizedDescription
                try? await Task.sleep(for: .seconds(4))
                notice = nil
            }
        }
    }

    private func run(_ tool: TextTool) {
        let new = tool.apply(document.text)
        guard new != document.text else { notice = "\(tool.title): nothing to change"; clearNotice(); return }
        document.text = new   // the text view takes it as one undoable replace
    }

    func clearNotice() {
        Task { try? await Task.sleep(for: .seconds(3)); notice = nil }
    }

    /// AI, Find, View, Text Tools. Size and font sit in the View menu on iOS and the Text menu bar menu on the Mac.
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup {
            #if os(iOS)
            Menu {
                Button { startInline() } label: { Label("Edit Line or Selection  ⌘K", systemImage: "text.cursor") }
                Button { chatting = true } label: { Label("Ask About File  ⇧⌘K", systemImage: "bubble.left") }
            } label: { Label("AI", systemImage: "sparkles") }
            Button { controller.find() } label: { Label("Find and Replace", systemImage: "magnifyingglass") }
                .disabled(previewing)
            Menu {
                Toggle(isOn: $showLineNumbers) { Label("Line Numbers", systemImage: "list.number") }
                Toggle(isOn: $showInvisibles) { Label("Invisibles", systemImage: "paragraphsign") }
                Button { lineInput = ""; goingToLine = true } label: { Label("Go to Line", systemImage: "arrow.right.to.line") }
                Button { outlining = true } label: { Label("Outline", systemImage: "list.bullet.indent") }
                Button { WatchNotes.send(document.text, name: fileURL?.lastPathComponent ?? "Untitled") } label: { Label("Send to Apple Watch", systemImage: "applewatch") }
                Toggle(isOn: $previewing) { Label("Markdown Preview", systemImage: "doc.richtext") }
                Picker(selection: $tabWidth.kept(as: "tabWidth")) {
                    ForEach([2.0, 4.0, 8.0], id: \.self) { Text("\(Int($0)) Spaces").tag($0) }
                } label: { Label("Tab Width", systemImage: "arrow.right.to.line.compact") }
                    .pickerStyle(.menu)
                WritingSettings()
                Divider()
                Toggle(isOn: $monospaced.kept(as: "monospaced")) { Label("Monospaced", systemImage: "textformat") }
                Button { Config.resize(to: fontSize + 1) } label: { Label("Bigger", systemImage: "textformat.size.larger") }
                Button { Config.resize(to: fontSize - 1) } label: { Label("Smaller", systemImage: "textformat.size.smaller") }
                Picker(selection: Binding(get: { theme }, set: { theme = $0; Config.applyTheme($0) })) {
                    ForEach(Config.themes) { Text($0.name).tag($0.name) }
                } label: { Label("Theme", systemImage: "paintpalette") }
                    .pickerStyle(.menu)
            } label: { Label("View", systemImage: "sidebar.squares.left") }
            #else
            Button { showAgent.toggle() } label: { Label("AI", systemImage: "sparkles") }
                .help("AI sidebar (⇧⌘K). ⌘K edits the line or selection; ⌘↩ writes at the cursor")
            Button { controller.find() } label: { Label("Find and Replace", systemImage: "magnifyingglass") }
                .help("Find and replace")
            Menu {
                Toggle(isOn: $showLineNumbers) { Label("Line Numbers", systemImage: "list.number") }
                Toggle(isOn: $showInvisibles) { Label("Invisibles", systemImage: "paragraphsign") }
                Button { lineInput = ""; goingToLine = true } label: { Label("Go to Line", systemImage: "arrow.right.to.line") }
                    .keyboardShortcut("l", modifiers: .command)
                Button { outlining = true } label: { Label("Outline", systemImage: "list.bullet.indent") }
                    .keyboardShortcut("o", modifiers: [.command, .shift])
                Toggle(isOn: $previewing) { Label("Markdown Preview", systemImage: "doc.richtext") }
                Divider()
                Button { quickOpening = true } label: { Label("Quick Open  ⌘P", systemImage: "magnifyingglass.circle") }
                Button { searchingFolder = true } label: { Label("Find in Folder  ⇧⌘F", systemImage: "doc.text.magnifyingglass") }
                Button { replacingInFolder = true } label: { Label("Replace in Folder  ⇧⌘H", systemImage: "arrow.left.arrow.right") }
                Toggle(isOn: $showFiles) { Label("Files  ⌃⌘S", systemImage: "sidebar.left") }
                Button { startInline() } label: { Label("Edit with AI  ⌘K", systemImage: "text.cursor") }
                Toggle(isOn: $showAgent) { Label("AI  ⇧⌘K", systemImage: "sidebar.right") }
                Toggle(isOn: $showPanel) { Label("Output, Terminal  ⌘J", systemImage: "rectangle.bottomthird.inset.filled") }
            } label: { Label("View", systemImage: "sidebar.squares.left") }
                .help("Go to Line, Outline, Markdown Preview, Files, Panel")
            #endif
            Menu {
                ForEach(TextTool.allCases) { tool in
                    Button { run(tool) } label: { Label(tool.title, systemImage: tool.icon) }
                }
            } label: { Label("Text Tools", systemImage: "wand.and.stars") }
                .help("Sort, de-duplicate, change case, fix whitespace")
        }
    }
}
