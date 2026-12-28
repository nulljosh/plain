// Takes the App Store screenshots: opens two sample files in the real app and photographs each screen.
// Run by tools/appstore-shots.sh through the Shots scheme, never by the Plain scheme's tests.

import XCTest

@MainActor
final class ShotTests: XCTestCase {
    private lazy var app = XCUIApplication()
    private var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    override func setUp() { continueAfterFailure = false }

    func testNotes() throws {
        try open("Trip Notes.md", Self.notes)
        try shot("01-line-numbers")
        try outline()
        try shot(isPad ? "03-outline" : "02-outline")
        if isPad {
            app.buttons["Done"].firstMatch.tap()
        } else {
            app.collectionViews["outlineList"].buttons.matching(NSPredicate(format: "label BEGINSWITH 'Packing'")).firstMatch.tap()
            skipIntro()
            try shot("03-jump-to-heading")
        }
        try pick("Markdown Preview")
        try shot(isPad ? "02-markdown-preview-side-by-side" : "04-markdown-preview")
    }

    func testCode() throws {
        try open("Counter.swift", Self.code)
        if isPad { try shot("05-code-line-numbers") }
        try outline()
        try shot(isPad ? "04-code-outline" : "05-code-outline")
    }

    /// Plain's own Documents: an app can't read a file in this test's folder. Every install of the app gets a new folder,
    /// and the test installs it again, so this is asked once Plain is running and never before.
    private func documents() throws -> URL {
        let all = URL(fileURLWithPath: try XCTUnwrap(ProcessInfo.processInfo.environment["APPS_DIR"], "run tools/appstore-shots.sh"))
        let ours = try FileManager.default.contentsOfDirectory(at: all, includingPropertiesForKeys: nil).first {
            NSDictionary(contentsOf: $0.appendingPathComponent(".com.apple.mobile_container_manager.metadata.plist"))?["MCMMetadataIdentifier"] as? String == "com.nulljosh.plain"
        }
        let docs = try XCTUnwrap(ours, "Plain has no folder in \(all.path)").appendingPathComponent("Documents")
        try FileManager.default.createDirectory(at: docs, withIntermediateDirectories: true)
        return docs
    }

    private func open(_ name: String, _ text: String) throws {
        app.launchArguments = ["-hasSeenWelcome", "YES"]
        app.launch()
        let file = try documents().appendingPathComponent(name)
        try text.write(to: file, atomically: true, encoding: .utf8)
        app.open(file)
        // On a slow cloud simulator opening a file can leave the Home screen up for a while: wait for Plain itself.
        if !app.wait(for: .runningForeground, timeout: 60) { app.activate() }
        skipIntro()
        let editor = app.textViews["editor"]
        // A slow simulator can drop to the Home screen instead of opening the file: ask once more.
        if !editor.waitForExistence(timeout: 30), app.state != .runningForeground {
            app.launch()
            app.open(file)
            _ = app.wait(for: .runningForeground, timeout: 60)
            skipIntro()
        }
        if !editor.waitForExistence(timeout: 60) {   // still in the file browser: pick it there, as a person would
            let stem = (name as NSString).deletingPathExtension
            let cell = app.cells.matching(NSPredicate(format: "label BEGINSWITH %@", stem)).firstMatch
            if cell.waitForExistence(timeout: 10) { cell.tap(); skipIntro() }
        }
        if !editor.waitForExistence(timeout: 20) {
            try shot("failed-" + (name as NSString).deletingPathExtension)
            XCTFail("\(name) did not open. On screen: \(app.debugDescription.prefix(3000))")
        }
    }

    /// The app's welcome, or the system keyboard's first-use tip.
    private func skipIntro() {
        let button = app.buttons["Continue"].firstMatch
        if button.waitForExistence(timeout: 3) { button.tap() }
    }

    private func outline() throws {
        try pick("Outline")
        XCTAssertTrue(app.collectionViews["outlineList"].waitForExistence(timeout: 10), "no outline")
    }

    /// Picks a row of the View menu, which a narrow iPhone may tuck under More.
    private func pick(_ item: String) throws {
        let view = app.buttons["View"].firstMatch
        if !(view.waitForExistence(timeout: 5) && view.isHittable) { app.buttons["More"].firstMatch.tap() }
        XCTAssertTrue(view.waitForExistence(timeout: 5), "no View menu")
        view.tap()
        let row = app.buttons[item].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5), "no \(item) in the View menu")
        row.tap()
    }

    private func shot(_ name: String) throws {
        Thread.sleep(forTimeInterval: 2)   // let menus and sheets settle
        let dir = try XCTUnwrap(ProcessInfo.processInfo.environment["SHOTS_DIR"], "run tools/appstore-shots.sh")
        try XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent(name + ".png"))
    }

    private static let notes = """
    # Trip notes

    Four days on the coast by train. Keep it **simple** and leave room for a slow morning.

    ## Plan

    1. Take the early train on Friday
    2. Walk the harbour before lunch
    3. Book a table for Saturday night

    ## Packing

    - Rain jacket and a warm layer
    - Walking shoes
    - Notebook, two pens
    - Charger and a spare cable

    > Pack the night before, then take one thing out.

    ### Rename the photos

    Run `sh rename.sh` in the folder, or paste this:

    ```
    for f in *.jpg; do
      mv "$f" "coast-$f"
    done
    ```

    ## Places to eat

    - The bakery by the station, open from seven
    - Fish and chips on the pier
    - The small cafe with the [garden](https://example.com)

    ## Walks

    The cliff path takes about _two hours_ each way. Check the tide first.

    ### Short

    Harbour to the lighthouse and back, all flat.

    ### Long

    Lighthouse to the next village, then the bus home.

    ## Budget

    - Train: 80
    - Room: 240
    - Food: 120

    ## After the trip

    1. Sort the photos
    2. Write to Sam
    3. Plan the next one
    """

    private static let code = """
    import Foundation

    // Counts how often each word appears.
    struct Counter {
        private var counts: [String: Int] = [:]

        mutating func add(_ word: String) {
            counts[word.lowercased(), default: 0] += 1
        }

        func top(_ limit: Int) -> [String] {
            let sorted = counts.sorted { $0.value > $1.value }
            return sorted.prefix(limit).map { $0.key }
        }
    }

    enum Source {
        case file(URL)
        case text(String)
    }

    final class Reader {
        private var counter = Counter()
        let source: Source

        init(source: Source) {
            self.source = source
        }

        func load() throws -> String {
            switch source {
            case .file(let url): return try String(contentsOf: url, encoding: .utf8)
            case .text(let text): return text
            }
        }

        func run() throws -> [String] {
            for word in try load().split(separator: " ") {
                counter.add(String(word))
            }
            return counter.top(10)
        }
    }

    func main() throws {
        let reader = Reader(source: .text("the sea and the sky"))
        print(try reader.run())
    }
    """
}
