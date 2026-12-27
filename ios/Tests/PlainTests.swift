import XCTest
import SwiftUI
import UniformTypeIdentifiers
@testable import Plain

final class StatsTests: XCTestCase {
    func testEmpty() { XCTAssertEqual(Stats(""), Stats(lines: 1, words: 0, characters: 0)) }
    func testSummaryPlurals() { XCTAssertEqual(Stats("a b").summary, "1 line, 2 words, 3 chars"); XCTAssertEqual(Stats("").summary, "1 line, 0 words, 0 chars") }
    func testOneLine() { XCTAssertEqual(Stats("hello world"), Stats(lines: 1, words: 2, characters: 11)) }
    func testTrailingNewline() { XCTAssertEqual(Stats("a\nb\n").lines, 2) }
    func testBlankLine() { XCTAssertEqual(Stats("a\n\nb").lines, 3) }
    func testGrapheme() { XCTAssertEqual(Stats("🍋‍🟩").characters, 1) }
    func testWhitespace() { XCTAssertEqual(Stats("  two\twords  ").words, 2) }
}

final class SniffTests: XCTestCase {
    func testPlain() { XCTAssertEqual(UTType.sniff("Dear Sam,\nSee you soon."), .plainText) }
    func testEmpty() { XCTAssertEqual(UTType.sniff(""), .plainText) }
    func testMarkdown() { XCTAssertEqual(UTType.sniff("# Title\n- one\n- two"), .markdown) }
    func testCode() { XCTAssertEqual(UTType.sniff("import Foundation\nfunc f() {\n    return\n}"), .sourceCode) }
    func testCapitalisedProseStaysPlain() { XCTAssertEqual(UTType.sniff("Let me know.\nReturn it Friday."), .plainText) }
}

final class HighlightTests: XCTestCase {
    func runs(_ s: String, _ t: UTType) -> [(String, Color?)] {
        var a = AttributedString(s)
        Highlighter(type: t, size: 15, monospaced: false).apply(&a)
        return a.runs.map { (String(a.characters[$0.range]), $0.foregroundColor) }
    }
    func testKeywordAndComment() {
        let r = runs("let x = 1 // hi", .swiftSource)
        XCTAssertEqual(r.first?.0, "let"); XCTAssertEqual(r.first?.1, Config.color("keywordColor"))
        XCTAssertEqual(r.last?.0, "// hi"); XCTAssertEqual(r.last?.1, Config.color("commentColor"))
    }
    func testHashComments() { XCTAssertEqual(runs("x = 1 # hi", .pythonScript).last?.0, "# hi") }
    func testMarkdownHeading() { XCTAssertEqual(runs("# Title\n`x`", .markdown).first?.0, "# Title") }
    func testPlainUntouched() { let r = runs("let x", .plainText); XCTAssertEqual(r.count, 1); XCTAssertNil(r.first?.1) }
    func testKindDetection() {
        XCTAssertEqual(UTType.markdown.kind, .markdown); XCTAssertEqual(UTType.json.kind, .code)
        XCTAssertEqual(UTType.shellScript.kind, .code); XCTAssertEqual(UTType.plainText.kind, .text)
    }
    func testUnterminatedStringDoesNotHang() { _ = runs(String(repeating: "\"", count: 5000), .swiftSource) }
}

final class DocumentTests: XCTestCase {
    func read(_ d: Data, _ t: UTType = .plainText) -> TextDocument { TextDocument(data: d, type: t) }
    func testUTF8() { XCTAssertEqual(read(Data("héllo".utf8)).text, "héllo") }
    func testInvalidBytesStillOpen() { XCTAssertTrue(read(Data([0xff, 0xfe, 0x41])).text.hasSuffix("A")) }
    func testLatin1Fallback() { XCTAssertEqual(read(Data([0x63, 0x61, 0x66, 0xe9])).text, "café") }
    func testEmpty() { XCTAssertEqual(read(Data()).text, "") }
    func testRoundTrip() throws {
        var d = TextDocument(); d.text = "a\nb"
        XCTAssertEqual(d.data, Data("a\nb".utf8))
    }
    func testEncodingAndEndingsSurviveASave() {
        let crlf = Data("a\r\nb\r\n".utf8)
        let d = read(crlf)
        XCTAssertEqual(d.text, "a\nb\n"); XCTAssertEqual(d.lineEnding, .crlf); XCTAssertEqual(d.data, crlf)
        let latin = Data([0x63, 0x61, 0x66, 0xe9, 0x0d])
        let l = read(latin)
        XCTAssertEqual(l.encoding, .windows1252); XCTAssertEqual(l.lineEnding, .cr); XCTAssertEqual(l.data, latin)
    }
    func testUTF16NeedsAMark() {
        var bytes: [UInt8] = [0xff, 0xfe]; bytes += Array("hi\n".utf16).flatMap { [UInt8($0 & 0xff), UInt8($0 >> 8)] }
        let d = read(Data(bytes))
        XCTAssertEqual(d.encoding, .utf16); XCTAssertEqual(d.text, "hi\n"); XCTAssertEqual(d.data, Data(bytes))
    }
    func testUnsavableCharacterFallsBackToUTF8() {
        var d = TextDocument(); d.text = "🍋"; d.encoding = .latin1
        XCTAssertEqual(d.data, Data("🍋".utf8))
    }
    func testTabWidthDrivesTabTools() {
        UserDefaults.standard.set(2.0, forKey: "tabWidth"); defer { UserDefaults.standard.removeObject(forKey: "tabWidth") }
        XCTAssertEqual(TextTool.tabsToSpaces.apply("\tx"), "  x")
        XCTAssertEqual(TextTool.spacesToTabs.apply("  x"), "\tx")
    }
    func testTabWidthDefaultsOnNonsense() {
        UserDefaults.standard.set(99.0, forKey: "tabWidth"); defer { UserDefaults.standard.removeObject(forKey: "tabWidth") }
        XCTAssertEqual(Config.tabWidth, 4)
    }
    func testTypeKept() { XCTAssertEqual(read(Data(), .swiftSource).type, .swiftSource) }
    func testSavingJSONAppliesConfig() {
        var d = TextDocument(data: Data(), type: .json); d.text = #"{"fontSize": 33}"#
        _ = d.data; XCTAssertEqual(UserDefaults.standard.double(forKey: "fontSize"), 33)
        UserDefaults.standard.removeObject(forKey: "fontSize")
    }
}

final class ConfigTests: XCTestCase {
    override func tearDown() { for k in Config.defaults.keys { UserDefaults.standard.removeObject(forKey: k) } }
    func testAppliesKnownKeys() {
        XCTAssertTrue(Config.apply(#"{"fontSize": 21, "junk": 1}"#))
        XCTAssertEqual(UserDefaults.standard.double(forKey: "fontSize"), 21)
        XCTAssertNil(UserDefaults.standard.object(forKey: "junk"))
    }
    func testRejectsProseAndUnrelatedJSON() {
        XCTAssertFalse(Config.apply("hello")); XCTAssertFalse(Config.apply(#"{"name": "x"}"#)); XCTAssertFalse(Config.apply("[1,2]"))
    }
    func testWrongTypeIgnored() {
        XCTAssertTrue(Config.apply(#"{"fontSize": "big", "monospaced": true}"#))
        XCTAssertNil(UserDefaults.standard.object(forKey: "fontSize"))
        XCTAssertTrue(UserDefaults.standard.bool(forKey: "monospaced"))
    }
    func testColour() {
        let def = Config.color("keywordColor")
        XCTAssertTrue(Config.apply(##"{"keywordColor": "#000000"}"##))
        XCTAssertEqual(Config.color("keywordColor"), Color(red: 0, green: 0, blue: 0))
        XCTAssertTrue(Config.apply(#"{"keywordColor": "red"}"#))
        XCTAssertEqual(Config.color("keywordColor"), def)
    }
    func testMenuChangeSurvivesALaunch() {
        Config.resize(to: 22); Config.set(["checkSpelling": true, "lineHeight": 1.5])
        for k in ["fontSize", "checkSpelling", "lineHeight"] { UserDefaults.standard.removeObject(forKey: k) }
        Config.load()   // what a launch does
        XCTAssertEqual(UserDefaults.standard.double(forKey: "fontSize"), 22)
        XCTAssertTrue(UserDefaults.standard.bool(forKey: "checkSpelling"))
        XCTAssertEqual(Config.lineHeight, 1.5)
        Config.set(Config.defaults)
    }
    func testSizeAndSpacingStayInRange() {
        Config.resize(to: 99); XCTAssertEqual(UserDefaults.standard.double(forKey: "fontSize"), 40)
        Config.resize(to: 2); XCTAssertEqual(UserDefaults.standard.double(forKey: "fontSize"), 9)
        UserDefaults.standard.set(9.0, forKey: "lineHeight"); XCTAssertEqual(Config.lineHeight, 1.25)
        Config.set(Config.defaults)
    }
    func testFileCreatedWithDefaults() throws {
        let d = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: Config.url)) as? [String: Any])
        XCTAssertEqual(Set(d.keys), Set(Config.defaults.keys))
    }
}

final class CompleteTests: XCTestCase {
    func testOfflineIsReported() async {
        guard (try? Data(contentsOf: URL(string: "http://localhost:11434/api/version")!)) == nil else {
            let out = try? await Complete.fill(prefix: "func add(a: Int, b: Int) -> Int {\n    ", suffix: "\n}")
            XCTAssertTrue(out?.contains("a + b") == true, "live Ollama fills the middle"); return
        }
        do { _ = try await Complete.fill(prefix: "x", suffix: ""); XCTFail("should throw") }
        catch { XCTAssertEqual(error.localizedDescription, CompleteError.offline.localizedDescription) }
    }
    func testInlineEdit() {
        XCTAssertEqual(InlineEdit.fit("let a = 2\n", to: "let a = 1"), "let a = 2")      // a line stays one line
        XCTAssertEqual(InlineEdit.fit("x\ny\n", to: "a\nb\n"), "x\ny\n")                 // a block keeps its newline
        XCTAssertEqual(InlineEdit.label("", line: 12), "line 12")
        XCTAssertEqual(InlineEdit.label("a\nb\nc", line: 1), "selection, 3 lines")
        XCTAssertEqual(InlineEdit.label("word", line: 1), "selection")
    }
    func testCaret() {
        let t = "ab\ncd\r\nüe"
        XCTAssertEqual(Caret.label(t, upTo: t.startIndex), "Ln 1, Col 1")
        XCTAssertEqual(Caret.label(t, upTo: t.index(t.startIndex, offsetBy: 4)), "Ln 2, Col 2")   // after "c"
        XCTAssertEqual(Caret.label(t, upTo: t.endIndex), "Ln 3, Col 3")                          // CRLF is one break
    }
    func testInsertable() {
        XCTAssertEqual(LLM.insertable("Sure:\n```python\ndef f():\n    return 1\n```\nDone."), "def f():\n    return 1\n")
        XCTAssertEqual(LLM.insertable("```\na\n```\ntext\n```\nb\n```"), "a\n\nb\n")
        XCTAssertEqual(LLM.insertable("just words"), "just words")
        XCTAssertEqual(LLM.insertable("UNKNOWN"), "UNKNOWN")
    }
    func testProviders() {
        XCTAssertEqual(LLMProvider.claude.defaultModel, "claude-opus-5-5")
        XCTAssertTrue(LLMProvider.claude.needsKey && LLMProvider.custom.needsKey)
        XCTAssertFalse(LLMProvider.apple.needsKey || LLMProvider.ollama.needsKey || LLMProvider.automatic.needsKey)
        XCTAssertTrue(LLMError.noKey("Claude").localizedDescription.contains("AI Settings"))
        XCTAssertEqual(LLMError.http(401, "").localizedDescription, "The API key was rejected.")
    }
    func testPickModel() {
        let base = "qwen2.5-coder:1.5b-base"
        XCTAssertEqual(Complete.pick([base, "llama3.2:latest"], wanted: base, chat: false), base)
        XCTAssertEqual(Complete.pick(["qwen2.5-coder:7b-base"], wanted: base, chat: false), "qwen2.5-coder:7b-base")
        XCTAssertNil(Complete.pick(["llama3.2:latest"], wanted: base, chat: false))           // FIM needs Qwen coder
        XCTAssertEqual(Complete.pick([base, "llama3.2:latest"], wanted: "qwen2.5-coder:1.5b", chat: true), "llama3.2:latest")
        XCTAssertEqual(Complete.pick(["llama3.2:latest", "qwen2.5-coder:7b"], wanted: "x", chat: true), "qwen2.5-coder:7b")
        XCTAssertEqual(Complete.pick(["llama3.2:latest"], wanted: "llama3.2", chat: true), "llama3.2:latest")
        XCTAssertNil(Complete.pick([base, "nomic-embed-text"], wanted: "x", chat: true))
    }
    func testEveryProviderIsListed() {
        XCTAssertEqual(LLMProvider.allCases.map(\.rawValue), ["automatic", "apple", "ollama", "claude", "custom"])
        for p in LLMProvider.allCases { XCTAssertFalse(p.title.isEmpty, p.rawValue) }
    }
    func testFallbackListIsTheClaudeModelsWeTest() {
        XCTAssertEqual(Set(LLM.claudeFallback), ["claude-opus-5-5", "claude-sonnet-5-5", "claude-fable-5-2", "claude-fable-5-1", "claude-opus-5"])
    }
    func testMessages() {
        XCTAssertTrue(CompleteError.noModel("m").localizedDescription.contains("ollama pull m"))
        XCTAssertTrue(CompleteError.badStatus(404).localizedDescription.contains("ollama pull"))
        XCTAssertTrue(CompleteError.badStatus(500).localizedDescription.contains("500"))
    }
}

/// Stands in for every AI server: canned replies by URL path, and a record of what was sent. No reply means offline.
final class StubServer: URLProtocol {
    static var replies: [String: (status: Int, json: String)] = [:]
    static var sent: [(request: URLRequest, body: [String: Any])] = []
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        var body = Data()
        if let s = request.httpBodyStream {   // URLSession hands the body over as a stream
            s.open(); defer { s.close() }
            var buf = [UInt8](repeating: 0, count: 4096)
            while true {
                let n = s.read(&buf, maxLength: 4096)
                if n <= 0 { break }
                body.append(contentsOf: buf[0..<n])
            }
        }
        Self.sent.append((request, (try? JSONSerialization.jsonObject(with: body)) as? [String: Any] ?? [:]))
        guard let url = request.url, let r = Self.replies[url.path],
              let resp = HTTPURLResponse(url: url, statusCode: r.status, httpVersion: nil, headerFields: nil) else {
            client?.urlProtocol(self, didFailWithError: URLError(.cannotConnectToHost)); return
        }
        client?.urlProtocol(self, didReceive: resp, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(r.json.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

final class LLMTests: XCTestCase {
    private let keys = ["llmProvider", "llmModel", "llmBaseURL"]
    private var saved: [String: Any] = [:]
    override func setUp() {
        for k in keys { saved[k] = UserDefaults.standard.object(forKey: k); UserDefaults.standard.removeObject(forKey: k) }
        StubServer.replies = [:]; StubServer.sent = []
        URLProtocol.registerClass(StubServer.self)
    }
    override func tearDown() {
        URLProtocol.unregisterClass(StubServer.self)
        for k in keys { UserDefaults.standard.set(saved[k], forKey: k) }
    }
    private func use(_ p: LLMProvider, model: String = "") {
        UserDefaults.standard.set(p.rawValue, forKey: "llmProvider"); UserDefaults.standard.set(model, forKey: "llmModel")
    }
    private func fails(_ want: LLMError, line: UInt = #line, _ call: () async throws -> String) async {
        do { _ = try await call(); XCTFail("should throw", line: line) }
        catch { XCTAssertEqual(error.localizedDescription, want.localizedDescription, line: line) }
    }

    func testAppleAnswersOrSaysUnavailable() async throws {
        use(.apple)
        guard LLM.appleReady else { await fails(.unavailable) { try await LLM.chat("hi") }; return }
        let out = try await LLM.chat("Reply with the word yes.")
        XCTAssertFalse(out.isEmpty, "live Apple Intelligence answers")
    }
    func testAutomaticFallsBackToOllama() async throws {
        try XCTSkipIf(LLM.appleReady, "Automatic picks Apple Intelligence here")
        use(.automatic)
        await fails(.unavailable) { try await LLM.chat("hi") }
        StubServer.replies = ["/api/tags": (200, #"{"models": [{"name": "llama3.2:latest"}]}"#),
                              "/api/chat": (200, #"{"message": {"content": "hello"}}"#)]
        let out = try await LLM.chat("hi")
        XCTAssertEqual(out, "hello")
    }
    func testOllamaUsesThePickedModel() async throws {
        StubServer.replies = ["/api/tags": (200, #"{"models": [{"name": "qwen2.5-coder:1.5b"}, {"name": "llama3.2:latest"}]}"#),
                              "/api/chat": (200, #"{"message": {"content": "hello"}}"#)]
        use(.ollama, model: "llama3.2")
        let out = try await LLM.chat("hi", context: "the file")
        XCTAssertEqual(out, "hello")
        XCTAssertEqual(StubServer.sent.last?.body["model"] as? String, "llama3.2:latest")
        use(.ollama)
        _ = try await LLM.chat("hi")
        XCTAssertEqual(StubServer.sent.last?.body["model"] as? String, "qwen2.5-coder:1.5b")
    }
    func testOllamaSaysWhatWentWrong() async {
        use(.ollama)
        let ready = #"{"models": [{"name": "llama3.2:latest"}]}"#
        let cases: [(tags: String, status: Int, chat: String, want: String)] = [
            (#"{"models": []}"#, 200, "{}", "ollama pull qwen2.5-coder:1.5b"),
            (ready, 404, "{}", "Model not found"),
            (ready, 500, "{}", "Ollama returned 500"),
            (ready, 200, "oops", "not JSON"),
            (ready, 200, #"{"message": {"content": " "}}"#, "Nothing to add here"),
        ]
        for c in cases {
            StubServer.replies = ["/api/tags": (200, c.tags), "/api/chat": (c.status, c.chat)]
            do { _ = try await LLM.chat("hi"); XCTFail("should throw: \(c.want)") }
            catch { XCTAssertTrue(error.localizedDescription.contains(c.want), "\(c.want), got \(error.localizedDescription)") }
        }
        StubServer.replies = [:]
        do { _ = try await LLM.chat("hi"); XCTFail("should throw when offline") }
        catch { XCTAssertEqual(error.localizedDescription, CompleteError.offline.localizedDescription) }
    }
    func testEveryClaudeModelIsSentAsPicked() async throws {
        StubServer.replies["/v1/messages"] = (200, #"{"stop_reason": "end_turn", "content": [{"type": "text", "text": "hello"}]}"#)
        let models = [("claude-opus-5-5", true), ("claude-sonnet-5-5", true), ("claude-fable-5-2", true),
                      ("claude-fable-5-1", true), ("claude-opus-5", true), ("some-other-model", false)]
        for (model, fallsBack) in models {
            use(.claude, model: model)
            let out = try await LLM.claude("hi", system: "s", key: "k")
            XCTAssertEqual(out, "hello", model)
            let sent = try XCTUnwrap(StubServer.sent.last)
            XCTAssertEqual(sent.body["model"] as? String, model)
            XCTAssertEqual(sent.body["fallbacks"] != nil, fallsBack, model)
            XCTAssertEqual(sent.request.value(forHTTPHeaderField: "anthropic-beta") != nil, fallsBack, model)
        }
    }
    func testRepliesInTheWrongShape() async {
        StubServer.replies = ["/v1/messages": (200, "{}"), "/v1/chat/completions": (200, "{}")]
        use(.claude)
        await fails(.badReply) { try await LLM.claude("hi", system: "s", key: "k") }
        use(.custom, model: "m"); UserDefaults.standard.set("http://localhost:9/v1", forKey: "llmBaseURL")
        await fails(.badReply) { try await LLM.chat("hi") }
    }
    func testClaude() async throws {
        use(.claude)
        let path = "/v1/messages"
        StubServer.replies[path] = (200, #"{"stop_reason": "end_turn", "content": [{"type": "thinking", "thinking": "x"}, {"type": "text", "text": "hello"}]}"#)
        let out = try await LLM.claude("hi", system: "s", key: "k")
        XCTAssertEqual(out, "hello")
        let sent = try XCTUnwrap(StubServer.sent.last)
        XCTAssertEqual(sent.request.value(forHTTPHeaderField: "x-api-key"), "k")
        XCTAssertEqual(sent.body["model"] as? String, LLMProvider.claude.defaultModel)
        XCTAssertEqual(sent.body["system"] as? String, "s")
        StubServer.replies[path] = (200, #"{"stop_reason": "refusal", "content": []}"#)
        await fails(.refused) { try await LLM.claude("hi", system: "s", key: "k") }
        StubServer.replies[path] = (401, #"{"error": {"message": "no"}}"#)
        await fails(.http(401, "no")) { try await LLM.claude("hi", system: "s", key: "k") }
        await fails(.noKey("Claude")) { try await LLM.claude("hi", system: "s", key: "") }
    }
    func testCustom() async throws {
        use(.custom, model: "m"); UserDefaults.standard.set("http://localhost:9/v1", forKey: "llmBaseURL")
        let path = "/v1/chat/completions"
        StubServer.replies[path] = (200, #"{"choices": [{"message": {"content": "hello"}}]}"#)
        let out = try await LLM.chat("hi", context: "the file")
        XCTAssertEqual(out, "hello")
        let sent = try XCTUnwrap(StubServer.sent.last)
        XCTAssertEqual(sent.body["model"] as? String, "m")
        let messages = try XCTUnwrap(sent.body["messages"] as? [[String: String]])
        XCTAssertEqual(messages.map { $0["role"] }, ["system", "user"])
        XCTAssertEqual(messages.last?["content"], "hi")
        XCTAssertTrue(messages.first?["content"]?.hasSuffix("the file") == true)
        StubServer.replies[path] = (200, #"{"choices": [{"message": {"content": "UNKNOWN"}}]}"#)
        await fails(.noAnswer) { try await LLM.chat("hi") }
        StubServer.replies[path] = (500, #"{"error": {"message": "busy"}}"#)
        await fails(.http(500, "busy")) { try await LLM.chat("hi") }
    }
    func testFillAsksThePickedModel() async throws {
        StubServer.replies = ["/api/tags": (200, #"{"models": [{"name": "qwen2.5-coder:1.5b-base"}]}"#),
                              "/api/generate": (200, #"{"response": "a + b"}"#),
                              "/v1/chat/completions": (200, #"{"choices": [{"message": {"content": "a - b"}}]}"#)]
        use(.ollama)
        let local = try await LLM.fill(prefix: "return ", suffix: "\n}", ext: "swift")
        XCTAssertEqual(local, "a + b")
        XCTAssertEqual(StubServer.sent.last?.body["prompt"] as? String, "<|fim_prefix|>return <|fim_suffix|>\n}<|fim_middle|>")
        use(.custom, model: "m"); UserDefaults.standard.set("http://localhost:9/v1", forKey: "llmBaseURL")
        let custom = try await LLM.fill(prefix: "return ", suffix: "\n}", ext: "swift")
        XCTAssertEqual(custom, "a - b")
        let messages = try XCTUnwrap(StubServer.sent.last?.body["messages"] as? [[String: String]])
        XCTAssertTrue(messages.last?["content"]?.hasSuffix("return <CURSOR>\n}") == true)
        // Automatic: Apple Intelligence when it's on (no request leaves), otherwise Ollama
        StubServer.sent = []; use(.automatic)
        _ = try? await LLM.fill(prefix: "return ", suffix: "\n}", ext: "swift")
        XCTAssertEqual(StubServer.sent.last?.request.url?.path, LLM.appleReady ? nil : "/api/generate")
    }

    func testFillAsksOtherProvidersForTheMissingPiece() async throws {
        use(.apple)
        if !LLM.appleReady { await fails(.unavailable) { try await LLM.fill(prefix: "a = ", suffix: "", ext: "py") } }
        use(.custom, model: "m"); UserDefaults.standard.set("http://localhost:9/v1", forKey: "llmBaseURL")
        StubServer.replies["/v1/chat/completions"] = (200, #"{"choices": [{"message": {"content": "1"}}]}"#)
        let out = try await LLM.fill(prefix: "a = ", suffix: "\n", ext: "py")
        XCTAssertEqual(out, "1")
        let sent = try XCTUnwrap(StubServer.sent.last)
        let messages = try XCTUnwrap(sent.body["messages"] as? [[String: String]])
        XCTAssertTrue(messages.last?["content"]?.contains("<CURSOR>") == true)
    }
}

final class TextToolTests: XCTestCase {
    func testSortsLinesNaturally() { XCTAssertEqual(TextTool.sortLines.apply("b\na10\na2\n"), "a2\na10\nb\n") }
    func testRemovesDuplicatesKeepingOrder() { XCTAssertEqual(TextTool.uniqueLines.apply("x\ny\nx\nz\ny"), "x\ny\nz") }
    func testReversesLines() { XCTAssertEqual(TextTool.reverseLines.apply("1\n2\n3"), "3\n2\n1") }
    func testTrimsTrailingWhitespaceOnly() { XCTAssertEqual(TextTool.trimTrailing.apply("a  \n  b\t\n"), "a\n  b\n") }
    func testChangesCase() {
        XCTAssertEqual(TextTool.uppercase.apply("hi"), "HI")
        XCTAssertEqual(TextTool.lowercase.apply("HI"), "hi")
        XCTAssertEqual(TextTool.titleCase.apply("hello big world"), "Hello Big World")
    }
    func testTabsAndSpacesRoundTrip() {
        XCTAssertEqual(TextTool.tabsToSpaces.apply("\tx"), "    x")
        XCTAssertEqual(TextTool.spacesToTabs.apply("    x"), "\tx")
    }
    func testEmptyTextIsSafe() { for t in TextTool.allCases { _ = t.apply("") } }
}

final class LineIndexTests: XCTestCase {
    func testEmptyIsOneLine() { let i = LineIndex(""); XCTAssertEqual(i.count, 1); XCTAssertEqual(i.line(at: 0), 1) }
    func testCountsLines() { XCTAssertEqual(LineIndex("a\nb\nc").count, 3) }
    func testTrailingNewlineStartsEmptyLine() { XCTAssertEqual(LineIndex("a\n").count, 2) }
    func testLineAtOffset() {
        let i = LineIndex("ab\ncd\n\nef")   // starts: 0, 3, 6, 7
        XCTAssertEqual(i.line(at: 0), 1); XCTAssertEqual(i.line(at: 2), 1); XCTAssertEqual(i.line(at: 3), 2)
        XCTAssertEqual(i.line(at: 6), 3); XCTAssertEqual(i.line(at: 7), 4); XCTAssertEqual(i.line(at: 99), 4); XCTAssertEqual(i.line(at: -5), 1)
    }
    func testOffsetOfLineClamps() {
        let i = LineIndex("ab\ncd\n\nef")
        XCTAssertEqual(i.offset(ofLine: 2), 3); XCTAssertEqual(i.offset(ofLine: 4), 7)
        XCTAssertEqual(i.offset(ofLine: 0), 0); XCTAssertEqual(i.offset(ofLine: 500), 7)
    }
    func testUTF16Offsets() { XCTAssertEqual(LineIndex("🍋\nx").offset(ofLine: 2), 3) }   // the lemon is two UTF-16 units
    func testWrappedLinesCountOnce() { XCTAssertEqual(LineIndex(String(repeating: "word ", count: 500)).count, 1) }
    func testParse() {
        XCTAssertEqual(LineIndex.parse(" 12 "), 12); XCTAssertNil(LineIndex.parse("0")); XCTAssertNil(LineIndex.parse("-3"))
        XCTAssertNil(LineIndex.parse("abc")); XCTAssertNil(LineIndex.parse(""))
    }
}

final class OutlineTests: XCTestCase {
    func testMarkdownHeadings() {
        let t = "# Title\ntext\n## Part one ##\n### Deep\n####### seven\n#nospace"
        XCTAssertEqual(Outline.items(in: t, kind: .markdown), [
            OutlineItem(line: 1, level: 0, title: "Title"), OutlineItem(line: 3, level: 1, title: "Part one"),
            OutlineItem(line: 4, level: 2, title: "Deep")])
    }
    func testMarkdownSkipsFencedCode() {
        let t = "# A\n```\n# not a heading\n```\n# B"
        XCTAssertEqual(Outline.items(in: t, kind: .markdown).map(\.title), ["A", "B"])
    }
    func testSwiftSymbols() {
        let t = "import X\npublic struct Foo {\n    func bar() {}\n}\nprivate func baz() {}\nlet x = 1"
        XCTAssertEqual(Outline.items(in: t, kind: .code), [
            OutlineItem(line: 2, level: 0, title: "struct Foo"), OutlineItem(line: 3, level: 1, title: "func bar"),
            OutlineItem(line: 5, level: 0, title: "func baz")])
    }
    func testPythonAndJS() {
        XCTAssertEqual(Outline.items(in: "class A:\n    def m(self):\n        pass\ndef f(): pass", kind: .code).map(\.title), ["class A", "def m", "def f"])
        XCTAssertEqual(Outline.items(in: "export function go() {}\nasync function w() {}", kind: .code).map(\.title), ["function go", "function w"])
    }
    func testPlainTextHasNone() { XCTAssertEqual(Outline.items(in: "# not markdown\nfunc x", kind: .text), []) }
    func testLineNumbersAreOneBased() { XCTAssertEqual(Outline.items(in: "\n\n# C", kind: .markdown).first?.line, 3) }
    func testWindowsLineEndings() { XCTAssertEqual(Outline.items(in: "# A\r\n## B\r\n", kind: .markdown).map(\.title), ["A", "B"]) }
}

final class MarkdownPreviewTests: XCTestCase {
    func testBlocks() {
        let t = "# Hi\n\nSome *text*\nmore\n\n- a\n  - b\n1. one\n> quote\n---\n```\ncode\n```"
        XCTAssertEqual(MarkdownPreview.blocks(t), [
            .heading(level: 1, text: "Hi"), .paragraph("Some *text* more"), .bullet(indent: 0, text: "a"), .bullet(indent: 1, text: "b"),
            .numbered(indent: 0, number: "1", text: "one"), .quote("quote"), .rule, .code("code")])
    }
    func testUnterminatedFenceStillShows() { XCTAssertEqual(MarkdownPreview.blocks("```\nx"), [.code("x")]) }
    func testEmpty() { XCTAssertEqual(MarkdownPreview.blocks(""), []) }
    func testInlineStyles() {
        let a = MarkdownPreview.inline("**bold** and `code`")
        XCTAssertEqual(String(a.characters), "bold and code")
        XCTAssertTrue(a.runs.count > 1)
    }
    func testInlineFallsBackToPlainText() {
        // Unbalanced or odd markup must still show the author's characters, never throw or go blank.
        for s in ["**unclosed", "[a](", "`", "_*_*", "\u{0}"] { XCTAssertFalse(String(MarkdownPreview.inline(s).characters).isEmpty) }
    }
    func testNeverChangesInput() { let t = "# x\n- y"; _ = MarkdownPreview.blocks(t); XCTAssertEqual(t, "# x\n- y") }

    func testPairs() {
        XCTAssertEqual(Pairs.closer(for: "(", prev: "f", next: nil), ")")
        XCTAssertEqual(Pairs.closer(for: "{", prev: " ", next: "\n"), "}")
        XCTAssertNil(Pairs.closer(for: "(", prev: nil, next: "x"))        // before a word: no pair
        XCTAssertNil(Pairs.closer(for: "'", prev: "t", next: nil))        // it's
        XCTAssertEqual(Pairs.closer(for: "\"", prev: "=", next: nil), "\"")
        XCTAssertNil(Pairs.closer(for: "a", prev: nil, next: nil))
        XCTAssertTrue(Pairs.stepsOver(")", next: ")"))
        XCTAssertFalse(Pairs.stepsOver(")", next: "x"))
    }
    func testThemes() {
        XCTAssertEqual(Config.themes.first?.name, "Plain")
        for t in Config.themes {
            XCTAssertEqual(Set(t.colors.keys), ["keywordColor", "stringColor", "numberColor", "commentColor", "linkColor"], t.name)
            for v in t.colors.values { XCTAssertTrue(v.count == 7 && v.hasPrefix("#") && UInt32(v.dropFirst(), radix: 16) != nil, "\(t.name) \(v)") }
        }
        // Plain matches the defaults, so picking it puts a file back the way it started
        for (k, v) in Config.themes[0].colors { XCTAssertEqual(Config.defaults[k] as? String, v) }
    }
    func testColourRegion() {
        let small = "a\nb\n" as NSString
        XCTAssertEqual(Highlighter.region(visible: NSRange(location: 1, length: 1), in: small), NSRange(location: 0, length: small.length))
        let big = String(repeating: "let a = 1\n", count: Highlighter.limit / 10 + 5000) as NSString
        let r = Highlighter.region(visible: NSRange(location: 200_000, length: 1_000), in: big, margin: 5_000)
        XCTAssertTrue(r.location <= 195_000 && NSMaxRange(r) >= 206_000 && r.length < 20_000)
        XCTAssertEqual(r.location % 10, 0)                     // starts on a line
        XCTAssertEqual(NSMaxRange(r) % 10, 0)                  // ends after a newline
    }
    func testLargeFileHasNoColour() {
        let h = Highlighter(type: .swiftSource, size: 15, monospaced: false)
        XCTAssertFalse(h.spans("let a = 1").isEmpty)
        XCTAssertTrue(h.spans(String(repeating: "let a = 1\n", count: Highlighter.limit / 10 + 1)).isEmpty)
    }
    func testFileTree() {
        let t = FileTree.build(["b.txt", "src/z.swift", "src/a/x.swift", "a.md", "file10.txt", "file2.txt"])
        XCTAssertEqual(t.map(\.name), ["src", "a.md", "b.txt", "file2.txt", "file10.txt"])   // folders first, Finder order
        XCTAssertEqual(t[0].children?.map(\.name), ["a", "z.swift"])
        XCTAssertEqual(t[0].children?[0].children?[0].path, "src/a/x.swift")
        XCTAssertNil(t[1].children)
    }
    func testQuickOpenRank() {
        let files = ["README.md", "ios/App/EditorView.swift", "ios/App/Stats.swift", "docs/roadmap.md", "cli/main.swift"]
        XCTAssertEqual(QuickOpen.rank("stats", in: files).first, "ios/App/Stats.swift")       // name prefix
        XCTAssertEqual(QuickOpen.rank("view", in: files), ["ios/App/EditorView.swift"])       // name contains
        XCTAssertEqual(QuickOpen.rank("rdmp", in: files), ["docs/roadmap.md"])               // in order
        XCTAssertEqual(QuickOpen.rank("zzz", in: files), [])
        XCTAssertEqual(QuickOpen.rank("", in: files), files)
    }
}
