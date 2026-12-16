// Find in Folder and Replace in Folder.
import XCTest
import SwiftUI
import UniformTypeIdentifiers
@testable import Plain

final class FolderTests: XCTestCase {
    func testFolderSearchRegex() {
        let t = "func a() {}\nlet b = 2\nfunc   c()"
        XCTAssertEqual(FolderSearch.lines(in: t, matching: "^func\\s+\\w", regex: true).map(\.line), [1, 3])
        XCTAssertEqual(FolderSearch.lines(in: t, matching: "^func\\s+\\w").count, 0)       // plain text, not a pattern
        XCTAssertTrue(FolderSearch.lines(in: t, matching: "([", regex: true).isEmpty)          // invalid: nothing, no crash
        XCTAssertFalse(FolderSearch.validRegex("(["))
    }
    func testFolderSearchLines() {
        let hits = FolderSearch.lines(in: "let a = 1\n  Let B = 2\nnone\nlet c", matching: "let", path: "x.swift", limit: 2)
        XCTAssertEqual(hits.map(\.line), [1, 2])                  // case-insensitive, stops at the limit
        XCTAssertEqual(hits[1].text, "Let B = 2")                 // trimmed
        XCTAssertEqual(hits[0].id, "x.swift:1")
        XCTAssertTrue(FolderSearch.lines(in: "abc", matching: "").isEmpty)
        XCTAssertTrue(FolderSearch.lines(in: "abc", matching: "z").isEmpty)
    }
    func testFolderReplaceLines() {
        // Mixed endings, a match at each end, no final newline: only the matched words change
        let t = "let a\r\nnone\nLET b let\rlast let"
        let c = FolderReplace.changes(in: t, replacing: "let", with: "$1", regex: false, path: "x")
        XCTAssertEqual(c.map(\.line), [1, 3, 4])
        XCTAssertEqual(c[1].after, "$1 b $1")                    // plain mode: $1 is just text
        XCTAssertTrue(FolderReplace.same(FolderReplace.apply(c, to: t), "$1 a\r\nnone\n$1 b $1\rlast $1"))
        XCTAssertTrue(FolderReplace.same(FolderReplace.apply([c[1]], to: t), "let a\r\nnone\n$1 b $1\rlast let"))   // the rest unticked
        // the same lines Find in Folder lists
        XCTAssertEqual(c.map(\.line), FolderSearch.lines(in: t, matching: "let").map(\.line))
    }
    func testFolderReplaceRegex() {
        let c = FolderReplace.changes(in: "foo(1)\nbar", replacing: "(\\w+)\\((\\d)\\)", with: "$1[$2]", regex: true)
        XCTAssertEqual(c.map(\.after), ["foo[1]"])
        XCTAssertTrue(FolderReplace.changes(in: "a", replacing: "([", with: "", regex: true).isEmpty)
        XCTAssertTrue(FolderReplace.changes(in: "a", replacing: "", with: "b", regex: false).isEmpty)
        XCTAssertTrue(FolderReplace.changes(in: "a.b", replacing: "a.b", with: "a.b", regex: false).isEmpty)   // no change, no row
        XCTAssertTrue(FolderReplace.changes(in: "axb", replacing: "a.b", with: "c", regex: false).isEmpty)     // . is a dot
    }
    func testFolderReplaceOnDisk() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let a = dir.appendingPathComponent("a.txt"), mark = Data([0xef, 0xbb, 0xbf])
        try (mark + Data("old\r\n".utf8)).write(to: a)
        try Data([0xff, 0x00, 0xfe]).write(to: dir.appendingPathComponent("b.bin"))
        try Data("old old".utf8).write(to: dir.appendingPathComponent("c.txt"))
        let files = ["a.txt", "b.bin", "c.txt"]
        let found = FolderReplace.plan("old", with: "new", regex: false, in: dir, files: files, open: ["c.txt": "unsaved old"])
        XCTAssertEqual(found.plans.map(\.path), ["a.txt", "c.txt"])
        XCTAssertEqual(found.plans[1].changes[0].after, "unsaved new")   // the open window's text wins over the disk
        XCTAssertFalse(found.more)
        XCTAssertTrue(FolderReplace.plan("old", with: "new", regex: false, in: dir, files: files, limit: 1).more)
        let p = found.plans[0], new = FolderReplace.apply(p.changes, to: p.source)
        XCTAssertTrue(FolderReplace.swap(a, from: p.source, to: new))
        XCTAssertEqual(try Data(contentsOf: a), mark + Data("new\r\n".utf8))     // byte order mark and CRLF kept
        XCTAssertFalse(FolderReplace.swap(a, from: p.source, to: "x"))            // moved on since: left alone
        XCTAssertEqual(try Data(contentsOf: a), mark + Data("new\r\n".utf8))
        XCTAssertTrue(FolderReplace.swap(a, from: new, to: p.source))             // undo
        XCTAssertEqual(try Data(contentsOf: a), mark + Data("old\r\n".utf8))
    }
}
