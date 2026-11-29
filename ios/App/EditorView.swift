import SwiftUI
import UniformTypeIdentifiers

struct EditorView: View {
    @Binding var document: TextDocument
    @AppStorage("monospaced") private var monospaced = false
    @AppStorage("fontSize") private var fontSize = 15.0
    @AppStorage("formatOnSave") private var formatOnSave = false
    @State private var text = AttributedString()
    @State private var selection = AttributedTextSelection()
    @State private var completing = false
    @State private var notice: String?
    @State private var recolorTask: Task<Void, Never>?
    @State private var finding = false
    @State private var previewing = false
    @State private var outlining = false
    @State private var goingToLine = false
    @State private var lineInput = ""
    @AppStorage("showLineNumbers") private var showLineNumbers = false
    /// Never saved yet: colour follows what the text looks like (issue 23).
    private let untitled: Bool
    /// Where the file lives; the Files sidebar opens its folder picker there.
    private let fileURL: URL?
    #if os(macOS)
    // Files sidebar and the Agent/Output/Terminal panel start hidden (issue 25): ⌃⌘S and ⌘J.
    @AppStorage("showFiles") private var showFiles = false
    @AppStorage("showPanel") private var showPanel = false
    @AppStorage("showAgent") private var showAgent = false
    @State private var quickOpening = false
    @State private var searchingFolder = false
    #endif
    #if os(iOS)
    @AppStorage("tabWidth") private var tabWidth = 4.0
    @Environment(\.horizontalSizeClass) private var sizeClass
    @StateObject private var controller = EditorController()
    @State private var chatting = false
    #endif

    /// The type colour and tools go by: the file's own, or a guess while it is untitled plain text.
    private var type: UTType { untitled && document.type.kind == .text ? .sniff(document.text) : document.type }
    private var highlighter: Highlighter { Highlighter(type: type, size: fontSize, monospaced: monospaced) }

    // Colour once, before the editor ever sees the string: no programmatic edit on open, so no
    // "Edited" flag and no cursor reset when a Mac tab comes back.
    init(document: Binding<TextDocument>, fileURL: URL? = nil) {
        _document = document
        self.fileURL = fileURL
        self.untitled = fileURL == nil
        #if os(macOS)
        let d = UserDefaults.standard
        let t = document.wrappedValue
        var a = AttributedString(t.text)
        Highlighter(type: untitled && t.type.kind == .text ? .sniff(t.text) : t.type, size: d.object(forKey: "fontSize") as? Double ?? 15, monospaced: d.bool(forKey: "monospaced")).apply(&a)
        _text = State(initialValue: a)
        #endif
    }

    var body: some View {
        #if os(macOS)
        HSplitView {
            if showFiles { FileListView(near: fileURL) }
            macosContent
        }
        // AI on the right (tall and narrow suits a chat), Output and Terminal under the code (wide lines).
        .inspector(isPresented: $showAgent) {
            ChatView(document: $document, selection: { selectedText }, insert: insertAtCaret)
                .inspectorColumnWidth(min: 260, ideal: 340, max: 520)
        }
        .background { panelShortcuts }
        .sheet(isPresented: $quickOpening) { QuickOpenSheet(near: fileURL) }
        .sheet(isPresented: $searchingFolder) { FolderSearchSheet(near: fileURL) }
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

    private var codeEditor: some View {
        CodeEditor(text: $document.text, type: type, size: fontSize, monospaced: monospaced,
                   showLineNumbers: showLineNumbers, tabWidth: Config.tabWidth, controller: controller)
            .id(tabWidth)   // a width change restyles through a fresh view; the text lives in the document
    }

    /// iPad keyboard commands. Invisible buttons, because a shortcut inside a closed iOS menu is not registered.
    private var keyboardShortcuts: some View {
        Group {
            Button("Go to Line") { lineInput = ""; goingToLine = true }.keyboardShortcut("l", modifiers: .command)
            Button("Outline") { outlining = true }.keyboardShortcut("o", modifiers: [.command, .shift])
            Button("Markdown Preview") { previewing.toggle() }.keyboardShortcut("p", modifiers: [.command, .shift])
            Button("Line Numbers") { showLineNumbers.toggle() }.keyboardShortcut("n", modifiers: [.command, .shift])
            Button("Agent") { chatting = true }.keyboardShortcut("k", modifiers: [.command, .shift])
            Button("Bigger") { fontSize = min(40, fontSize + 1) }.keyboardShortcut("=", modifiers: .command)
            Button("Smaller") { fontSize = max(9, fontSize - 1) }.keyboardShortcut("-", modifiers: .command)
            Button("Actual Size") { fontSize = 15 }.keyboardShortcut("0", modifiers: .command)
            Button("Monospaced") { monospaced.toggle() }.keyboardShortcut("m", modifiers: [.command, .shift])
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
            Group {
                if previewing { HSplitView { macEditor; preview } } else { macEditor }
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

    /// ⌃⌘S, ⌘J, ⇧⌘K (AI), ⌘P (quick open), ⇧⌘F (find in folder) and ⌘↩ . Invisible buttons, so the shortcut works without opening a menu and fires once.
    private var panelShortcuts: some View {
        Group {
            Button("Files") { showFiles.toggle() }.keyboardShortcut("s", modifiers: [.control, .command])
            Button("Panel") { showPanel.toggle() }.keyboardShortcut("j", modifiers: .command)
            Button("AI") { showAgent.toggle() }.keyboardShortcut("k", modifiers: [.command, .shift])
            Button("Complete") { complete() }.keyboardShortcut(.return, modifiers: .command)
            Button("Quick Open") { quickOpening = true }.keyboardShortcut("p", modifiers: .command)
            Button("Find in Folder") { searchingFolder = true }.keyboardShortcut("f", modifiers: [.command, .shift])
        }
        .opacity(0)
        .accessibilityHidden(true)
    }

    /// The selected text, or nil for a bare caret (Agent context).
    private var selectedText: String? {
        guard case .ranges(let rs) = selection.indices(in: text) else { return nil }
        let out = rs.ranges.map { String(text[$0].characters) }.joined(separator: "\n")
        return out.isEmpty ? nil : out
    }

    /// Agent's Insert: the reply goes in at the caret, replacing any selection.
    private func insertAtCaret(_ s: String) {
        let at = selection.indices(in: text)
        text.transform(updating: &selection) { t in
            switch at {
            case .insertionPoint(let i): t.insert(AttributedString(s), at: i)
            case .ranges(let rs): if let r = rs.ranges.first { t.replaceSubrange(r, with: AttributedString(s)) }
            }
        }
    }

    /// A Find in Folder hit asked for a line in this file: take it, once.
    private func goToPendingLine() {
        guard let url = fileURL, let line = Workspace.pendingLine.removeValue(forKey: Workspace.key(url)) else { return }
        // The text view may only just exist; give it a beat, as the iOS jump does.
        Task { try? await Task.sleep(for: .milliseconds(150)); jump(to: line) }
    }

    /// Puts the caret at the start of a 1-based line. TextEditor scrolls to keep the caret in view.
    private func jump(to line: Int) {
        let s = String(text.characters)
        let off = LineIndex(s).offset(ofLine: line)
        let n = s.distance(from: s.startIndex, to: String.Index(utf16Offset: off, in: s))
        let i = text.characters.index(text.startIndex, offsetBy: n)
        selection = AttributedTextSelection(range: i..<i)
    }

    private var macEditor: some View {
            TextEditor(text: $text, selection: $selection)
                // Colour lives in the view; the document stays a String.
                .onChange(of: text) { if String(text.characters) != document.text { document.text = String(text.characters); recolorSoon() } }
                .onChange(of: document.text) { if String(text.characters) != document.text { text = AttributedString(document.text); recolor() } }  // undo, revert, iCloud
                .onChange(of: fontSize) { recolor() }
                .onChange(of: monospaced) { recolor() }
                .lineSpacing(fontSize * 0.25)
                .autocorrectionDisabled()
                #if os(iOS)
                .textInputAutocapitalization(.never)
                .scrollDismissesKeyboard(.interactively)
                #endif
                .findNavigator(isPresented: $finding)
                .scrollContentBackground(.hidden)
                .background(LineRulerAttach(shown: showLineNumbers))
                .padding(.horizontal, 16)
                .padding(.top, 8)
    }
    #endif

    private var preview: some View { MarkdownPreviewView(text: document.text, size: fontSize) }

    private func goToLine() {
        defer { lineInput = "" }
        guard let n = LineIndex.parse(lineInput) else { notice = "Not a line number"; clearNotice(); return }
        jump(to: n)
    }

    // Ask the AI model (AI Settings) to write at the cursor. Inserts at wherever the cursor is when the answer arrives.
    private func complete() {
        guard !completing, case .insertionPoint(let i) = selection.indices(in: text) else { return }
        let s = String(text.characters)
        let k = s.index(s.startIndex, offsetBy: text.characters.distance(from: text.startIndex, to: i))
        completing = true
        Task {
            defer { completing = false }
            do {
                let out = try await LLM.fill(prefix: String(s[..<k]), suffix: String(s[k...]), ext: type.preferredFilenameExtension ?? "txt")
                guard case .insertionPoint(let j) = selection.indices(in: text) else { return }
                text.transform(updating: &selection) { $0.insert(AttributedString(out), at: j) }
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
        document.text = new
        text = AttributedString(new)
        recolor()
    }

    private func clearNotice() {
        Task { try? await Task.sleep(for: .seconds(3)); notice = nil }
    }

    /// While typing, colour waits for a 250 ms pause instead of running on every key.
    private func recolorSoon() {
        recolorTask?.cancel()
        recolorTask = Task { try? await Task.sleep(for: .milliseconds(250)); if !Task.isCancelled { recolor() } }
    }

    private func recolor() {
        let h = highlighter
        text.transform(updating: &selection) {
            // An untitled guess that falls back to plain text drops the colour it had.
            if untitled && h.type.kind == .text { $0.foregroundColor = nil; $0.font = nil }
            h.apply(&$0)
        }
    }

    private var caretLabel: String {
        #if os(iOS)
        controller.caret
        #else
        guard case .insertionPoint(let i) = selection.indices(in: text) else { return "" }
        let s = document.text, n = text.characters.distance(from: text.startIndex, to: i)
        return Caret.label(s, upTo: s.index(s.startIndex, offsetBy: min(n, s.count)))
        #endif
    }

    private var footer: some View {
        HStack {
            if let notice { Text(notice).foregroundStyle(.red).lineLimit(1) }
            else if type.kind != .text && document.text.utf8.count > Highlighter.limit { Text("Large file: no colour").foregroundStyle(.secondary) }
            Spacer()
            formatMenu
            Text(caretLabel).monospacedDigit().foregroundStyle(.secondary)
            Text(Stats(document.text).summary).monospacedDigit().foregroundStyle(.secondary)
        }
            .font(.footnote)
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .background(.bar)
    }

    /// What the file is on disk, and the place to change it.
    private var formatMenu: some View {
        Menu("\(document.encoding.rawValue) · \(document.lineEnding.title)") {
            Picker("Encoding", selection: $document.encoding) {
                ForEach(TextEncoding.allCases) { Text($0.rawValue).tag($0).disabled(!document.text.canBeConverted(to: $0.encoding)) }
            }
            .pickerStyle(.inline)
            Picker("Line Endings", selection: $document.lineEnding) {
                ForEach(LineEnding.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.inline)
        }
        .fixedSize()
        .accessibilityIdentifier("formatMenu")
    }

    /// AI, Find, View, Text Tools. Size and font sit in the View menu on iOS and the Text menu bar menu on the Mac.
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup {
            #if os(iOS)
            Button { chatting = true } label: { Label("AI", systemImage: "sparkles") }
            Button { controller.find() } label: { Label("Find and Replace", systemImage: "magnifyingglass") }
                .disabled(previewing)
            Menu {
                Toggle(isOn: $showLineNumbers) { Label("Line Numbers", systemImage: "list.number") }
                Button { lineInput = ""; goingToLine = true } label: { Label("Go to Line", systemImage: "arrow.right.to.line") }
                Button { outlining = true } label: { Label("Outline", systemImage: "list.bullet.indent") }
                Toggle(isOn: $previewing) { Label("Markdown Preview", systemImage: "doc.richtext") }
                Picker(selection: $tabWidth) {
                    ForEach([2.0, 4.0, 8.0], id: \.self) { Text("\(Int($0)) Spaces").tag($0) }
                } label: { Label("Tab Width", systemImage: "arrow.right.to.line.compact") }
                    .pickerStyle(.menu)
                Divider()
                Toggle(isOn: $monospaced) { Label("Monospaced", systemImage: "textformat") }
                Button { fontSize = min(40, fontSize + 1) } label: { Label("Bigger", systemImage: "textformat.size.larger") }
                Button { fontSize = max(9, fontSize - 1) } label: { Label("Smaller", systemImage: "textformat.size.smaller") }
            } label: { Label("View", systemImage: "sidebar.squares.left") }
            #else
            Button { showAgent.toggle() } label: { Label("AI", systemImage: "sparkles") }
                .help("Ask or write with AI (⇧⌘K); ⌘↩ writes at the cursor")
            Button { finding.toggle() } label: { Label("Find and Replace", systemImage: "magnifyingglass") }
                .help("Find and replace")
            Menu {
                Toggle(isOn: $showLineNumbers) { Label("Line Numbers", systemImage: "list.number") }
                Button { lineInput = ""; goingToLine = true } label: { Label("Go to Line", systemImage: "arrow.right.to.line") }
                    .keyboardShortcut("l", modifiers: .command)
                Button { outlining = true } label: { Label("Outline", systemImage: "list.bullet.indent") }
                    .keyboardShortcut("o", modifiers: [.command, .shift])
                Toggle(isOn: $previewing) { Label("Markdown Preview", systemImage: "doc.richtext") }
                Divider()
                Button { quickOpening = true } label: { Label("Quick Open  ⌘P", systemImage: "magnifyingglass.circle") }
                Button { searchingFolder = true } label: { Label("Find in Folder  ⇧⌘F", systemImage: "doc.text.magnifyingglass") }
                Toggle(isOn: $showFiles) { Label("Files  ⌃⌘S", systemImage: "sidebar.left") }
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
