// First launch: one calm screen in the Apple Stocks style, three rows, one button. Shown once.
// iOS presents it over the document browser; the Mac shows it in its own window (PlainApp's AppDelegate).
// Launch with `-hasSeenWelcome YES` to skip it (QA does).

import SwiftUI

struct WelcomeView: View {
    let done: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 48) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Welcome to").foregroundStyle(.tint)
                        Text("Plaintxt")
                    }
                    .font(.largeTitle.bold())
                    VStack(alignment: .leading, spacing: 32) {
                        row("doc.text", "Plain files", "Text, Markdown and code open fast and save exactly as they were.")
                        row("sparkles", "AI you choose", "Ask about a file, or press ⌘K to rewrite a line. Claude, a local model or Apple Intelligence.")
                        #if os(macOS)
                        row("folder", "A whole folder", "Open a folder for a file tree, quick open with ⌘P and find in folder with ⇧⌘F.")
                        #else
                        row("number", "Made for code", "Line numbers, an outline, Go to Line and a key row for brackets.")
                        #endif
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, topPadding)
            }
            .scrollBounceBehavior(.basedOnSize)

            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "lock.fill").foregroundStyle(.tint)
                Text("Nothing is collected. Your text leaves this device only if you pick a cloud model.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .padding(.bottom, 20)
            .accessibilityElement(children: .combine)

            Button(action: done) {
                Text("Continue").font(.headline).frame(maxWidth: .infinity, minHeight: 50)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .keyboardShortcut(.defaultAction)
            .padding(.bottom, 8)
        }
        .padding(.horizontal, 32)
        .padding(.bottom, bottomPadding)
    }

    #if os(macOS)
    private let topPadding: CGFloat = 56, bottomPadding: CGFloat = 24
    #else
    private let topPadding: CGFloat = 120, bottomPadding: CGFloat = 0
    #endif

    private func row(_ symbol: String, _ title: String, _ body: String) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: symbol).font(.title).foregroundStyle(.tint).frame(width: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(body).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

enum Welcome {
    static var seen: Bool {
        get { UserDefaults.standard.bool(forKey: "hasSeenWelcome") }
        set { UserDefaults.standard.set(newValue, forKey: "hasSeenWelcome") }
    }

    #if os(iOS)
    /// Over whatever is on screen (the document browser at launch), full screen, once.
    @MainActor static func presentIfNeeded() {
        guard !seen, let root = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first?.rootViewController
        else { return }
        var top = root
        while let next = top.presentedViewController { top = next }
        var host: UIViewController?
        let vc = UIHostingController(rootView: WelcomeView { seen = true; host?.dismiss(animated: true) })
        host = vc
        vc.modalPresentationStyle = .fullScreen
        top.present(vc, animated: false)
    }
    #else
    private static var window: NSWindow?

    /// Its own small window at launch, once. Continue closes it and offers the Open panel.
    @MainActor static func showIfNeeded() {
        guard !seen else { return }
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 460, height: 620), styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        w.titlebarAppearsTransparent = true
        w.titleVisibility = .hidden
        w.isReleasedWhenClosed = false
        w.contentView = NSHostingView(rootView: WelcomeView {
            seen = true
            window?.close(); window = nil
            NSDocumentController.shared.openDocument(nil)
        })
        w.center()
        w.makeKeyAndOrderFront(nil)
        window = w
    }
    #endif
}
