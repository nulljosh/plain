// Plain's AI: one place that picks the model and talks to it. Four providers:
//   Apple     on-device Apple Intelligence (no key, nothing leaves the device)
//   Ollama    a model on this Mac (localhost:11434)
//   Claude    Anthropic's Messages API with your API key
//   Custom    any OpenAI-compatible server: LM Studio, llama.cpp, OpenRouter, your own (base URL + key + model)
// "Automatic" means Apple if it's available, else Ollama. API keys live in the Keychain, never in plain.json.
// ponytail: no streaming, one request at a time; stream when replies get long enough to wait on.

import Foundation
import Security
import FoundationModels

enum LLMProvider: String, CaseIterable, Identifiable {
    case automatic, apple, ollama, claude, custom
    var id: String { rawValue }
    var title: String {
        switch self {
        case .automatic: "Automatic"
        case .apple: "Apple Intelligence"
        case .ollama: "Ollama (this Mac)"
        case .claude: "Claude"
        case .custom: "Custom (OpenAI-compatible)"
        }
    }
    var needsKey: Bool { self == .claude || self == .custom }
    var defaultModel: String {
        switch self {
        case .claude: "claude-opus-5-5"
        case .ollama: Complete.chatModel
        default: ""
        }
    }
}

enum LLMError: LocalizedError {
    case noKey(String), http(Int, String), refused, badReply, unavailable, noAnswer
    var errorDescription: String? {
        switch self {
        case .noKey(let p): "Add your \(p) API key in AI Settings."
        case .http(let c, let m): c == 401 ? "The API key was rejected." : "The server returned \(c)\(m.isEmpty ? "" : ": \(m)")"
        case .refused: "The model declined this request."
        case .badReply: "The server's reply wasn't in the expected shape."
        case .unavailable: "No model is ready. Pick one in AI Settings, or turn on Apple Intelligence."
        case .noAnswer: "The model had no answer for that. Try asking another way."
        }
    }
}

enum LLM {
    static let system = "You help with the file open in a plain text editor. Answer briefly and plainly."

    /// Claude models that get the server-side fallback. The tests check this list.
    static let claudeFallback = ["claude-opus-5-5", "claude-sonnet-5-5", "claude-fable-5-2", "claude-fable-5-1", "claude-opus-5"]

    private static var d: UserDefaults { .standard }
    static var provider: LLMProvider { LLMProvider(rawValue: d.string(forKey: "llmProvider") ?? "") ?? .automatic }
    static var model: String { (d.string(forKey: "llmModel")).flatMap { $0.isEmpty ? nil : $0 } ?? provider.defaultModel }
    static var baseURL: String { d.string(forKey: "llmBaseURL") ?? "http://localhost:1234/v1" }

    /// A chat reply from whichever model is picked. `context` (the file or the selection) rides in the system
    /// prompt, so the user message is only the request: a router-style model like Samantha reads just that.
    static func chat(_ user: String, context: String = "", system: String = system) async throws -> String {
        let system = context.isEmpty ? system : system + "\n\n" + context
        switch provider {
        case .automatic:
            if appleReady { return try await apple(user, system: system) }
            do { return try await Complete.chat(system: system, user: user) } catch CompleteError.offline { throw LLMError.unavailable }
        case .apple: return try await apple(user, system: system)
        case .ollama: return try await Complete.chat(system: system, user: user, model: model)
        case .claude: return try await claude(user, system: system)
        case .custom: return try await custom(user, system: system)
        }
    }

    /// Writes what belongs at the cursor (⌘↩). Ollama keeps its fill-in-the-middle model; every other
    /// provider gets the text around the cursor and is asked for only the missing piece. Automatic picks as in `chat`.
    static func fill(prefix: String, suffix: String, ext: String) async throws -> String {
        switch provider {
        case .automatic where !appleReady, .ollama: return try await Complete.fill(prefix: prefix, suffix: suffix)
        default:
            let ask = "Here is a .\(ext) file with the cursor marked <CURSOR>. Write only the text that belongs at the cursor: no explanation, no code fences, nothing that is already there.\n\n\(prefix.suffix(6000))<CURSOR>\(suffix.prefix(2000))"
            return try await chat(ask, system: "You complete text and code inside an editor. Reply with the inserted text only.")
        }
    }

    /// What goes into the document from a reply: the code inside ``` fences when there are any (all blocks,
    /// joined), else the reply as is. Models wrap code in prose; the file wants only the code.
    static func insertable(_ reply: String) -> String {
        var blocks: [String] = [], inside = false, current: [Substring] = []
        for line in reply.split(separator: "\n", omittingEmptySubsequences: false) {
            if line.trimmingCharacters(in: .whitespaces).hasPrefix("```") {
                if inside { blocks.append(current.joined(separator: "\n")); current = [] }
                inside.toggle()
            } else if inside { current.append(line) }
        }
        return blocks.isEmpty ? reply : blocks.joined(separator: "\n\n") + "\n"
    }

    // MARK: providers

    /// Apple Intelligence: iOS/macOS 26 with it turned on. Older systems (back to macOS 14 and iOS 17) say no here
    /// and Automatic falls through to Ollama.
    static var appleReady: Bool {
        guard #available(iOS 26, macOS 26, *) else { return false }
        if case .available = SystemLanguageModel.default.availability { return true }
        return false
    }

    private static func apple(_ user: String, system: String) async throws -> String {
        guard #available(iOS 26, macOS 26, *), appleReady else { throw LLMError.unavailable }
        return try await LanguageModelSession(instructions: system).respond(to: user).content
    }

    /// Anthropic Messages API over URLSession (Swift has no official SDK). Server-side fallback is on for the
    /// models that support it, so a refusal is retried on another model instead of coming back empty.
    /// `key` is a parameter so the tests never touch the real one.
    static func claude(_ user: String, system: String, key: String? = Keychain.get("claude")) async throws -> String {
        guard let key, !key.isEmpty else { throw LLMError.noKey("Claude") }
        var r = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        r.httpMethod = "POST"
        r.timeoutInterval = 300
        r.setValue("application/json", forHTTPHeaderField: "content-type")
        r.setValue(key, forHTTPHeaderField: "x-api-key")
        r.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
        var body: [String: Any] = ["model": model, "max_tokens": 16000, "system": system,
                                   "messages": [["role": "user", "content": user]]]
        if claudeFallback.contains(model) {
            r.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta")
            body["fallbacks"] = "default"
        }
        r.httpBody = try JSONSerialization.data(withJSONObject: body)
        let j = try await send(r)
        if j["stop_reason"] as? String == "refusal" { throw LLMError.refused }
        guard let blocks = j["content"] as? [[String: Any]] else { throw LLMError.badReply }
        let text = blocks.filter { $0["type"] as? String == "text" }.compactMap { $0["text"] as? String }.joined()
        guard !text.isEmpty else { throw LLMError.badReply }
        return text
    }

    /// Any server that speaks OpenAI's /chat/completions.
    private static func custom(_ user: String, system: String) async throws -> String {
        guard let url = URL(string: baseURL.trimmingCharacters(in: .whitespaces))?.appendingPathComponent("chat/completions") else { throw LLMError.badReply }
        var r = URLRequest(url: url)
        r.httpMethod = "POST"
        r.timeoutInterval = 300
        r.setValue("application/json", forHTTPHeaderField: "content-type")
        if let key = Keychain.get("custom"), !key.isEmpty { r.setValue("Bearer \(key)", forHTTPHeaderField: "authorization") }
        r.httpBody = try JSONSerialization.data(withJSONObject: [
            "model": model, "messages": [["role": "system", "content": system], ["role": "user", "content": user]],
        ])
        let j = try await send(r)
        guard let text = ((j["choices"] as? [[String: Any]])?.first?["message"] as? [String: Any])?["content"] as? String,
              !text.isEmpty else { throw LLMError.badReply }
        if text == "UNKNOWN" { throw LLMError.noAnswer }   // Samantha's (and Nimble's) "I have nothing for this"
        return text
    }

    private static func send(_ r: URLRequest) async throws -> [String: Any] {
        let (data, resp) = try await URLSession.shared.data(for: r)
        let j = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(code) else {
            let msg = ((j["error"] as? [String: Any])?["message"] as? String) ?? ""
            throw LLMError.http(code, String(msg.prefix(200)))
        }
        return j
    }
}

/// API keys in the Keychain, one per provider.
enum Keychain {
    private static func query(_ account: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "Plain AI", kSecAttrAccount as String: account]
    }
    static func get(_ account: String) -> String? {
        var q = query(account); q[kSecReturnData as String] = true
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }
    static func set(_ value: String, for account: String) {
        SecItemDelete(query(account) as CFDictionary)
        guard !value.isEmpty else { return }
        var q = query(account); q[kSecValueData as String] = Data(value.utf8)
        SecItemAdd(q as CFDictionary, nil)
    }
}
