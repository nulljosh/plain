// Local models on this Mac through Ollama: fill-in-the-middle at the cursor (⌘↩) and Agent chat when Apple
// Intelligence is off. Before each call it asks Ollama what is installed, so a missing model gets a setup line
// (what to pull, how big, how much disk is free) instead of a bare 404.
// ponytail: no ghost text, no streaming, Mac only (Ollama listens on localhost). A model picker and a LAN host
// for iPhone are the two upgrades; add when someone asks.

import Foundation

enum CompleteError: LocalizedError {
    case offline, badStatus(Int), badReply, empty, noModel(String)
    var errorDescription: String? {
        switch self {
        case .offline: "Ollama isn't running. Get it at ollama.com, open it, then try again."
        case .badStatus(let c): c == 404 ? "Model not found. In Terminal: ollama pull \(Complete.model)" : "Ollama returned \(c)"
        case .badReply: "Ollama sent something that is not JSON"
        case .empty: "Nothing to add here"
        case .noModel(let m):
            "No model for this yet. In Terminal: ollama pull \(m) (about 1 GB\(Complete.freeSpace.map { ", \($0) GB free" } ?? ""))"
        }
    }
}

enum Complete {
    /// Fill-in-the-middle needs a Qwen coder base model; chat needs any instruct model.
    static var model: String { UserDefaults.standard.string(forKey: "model") ?? "qwen2.5-coder:1.5b-base" }
    static let chatModel = "qwen2.5-coder:1.5b"
    static let host = URL(string: "http://localhost:11434")!

    /// The model to use from what is installed: the configured one if present, else the best fit.
    /// Fill wants a qwen2.5-coder model (the FIM tokens are Qwen's); chat skips base and embedding models.
    static func pick(_ installed: [String], wanted: String, chat: Bool) -> String? {
        let names = installed.filter { !$0.contains("embed") }
        let has = { (m: String) in names.first { $0 == m || $0 == m + ":latest" } }
        if chat {
            let talkers = names.filter { !$0.contains("base") }
            if !wanted.contains("base"), let w = has(wanted) { return w }
            return talkers.first { $0.contains("coder") } ?? talkers.first
        }
        return has(wanted) ?? names.first { $0.hasPrefix("qwen2.5-coder") }
    }

    /// Installed model names, or nil when Ollama isn't answering.
    static func installed() async -> [String]? {
        var r = URLRequest(url: host.appendingPathComponent("api/tags")); r.timeoutInterval = 3
        guard let (d, _) = try? await URLSession.shared.data(for: r),
              let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
              let models = j["models"] as? [[String: Any]] else { return nil }
        return models.compactMap { $0["name"] as? String }
    }

    /// Free space on the home volume in whole GB, for the "pull this model" hint.
    static var freeSpace: Int? {
        let v = try? URL(fileURLWithPath: NSHomeDirectory()).resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        return v?.volumeAvailableCapacityForImportantUsage.map { Int($0 / 1_000_000_000) }
    }

    private static func resolve(_ wanted: String, chat: Bool) async throws -> String {
        guard let list = await installed() else { throw CompleteError.offline }
        guard let m = pick(list, wanted: wanted, chat: chat) else { throw CompleteError.noModel(wanted) }
        return m
    }

    private static func post(_ path: String, _ body: [String: Any]) async throws -> [String: Any] {
        var r = URLRequest(url: host.appendingPathComponent(path))
        r.httpMethod = "POST"
        r.httpBody = try JSONSerialization.data(withJSONObject: body)
        r.timeoutInterval = 60
        let d: Data, resp: URLResponse
        do { (d, resp) = try await URLSession.shared.data(for: r) } catch { throw CompleteError.offline }
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(code) else { throw CompleteError.badStatus(code) }
        guard let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { throw CompleteError.badReply }
        return j
    }

    static func fill(prefix: String, suffix: String) async throws -> String {
        let j = try await post("api/generate", [
            "model": try await resolve(model, chat: false), "raw": true, "stream": false,
            "prompt": "<|fim_prefix|>\(prefix.suffix(4000))<|fim_suffix|>\(suffix.prefix(1000))<|fim_middle|>",
            "options": ["num_predict": 96, "temperature": 0.2,
                        "stop": ["<|fim_prefix|>", "<|fim_suffix|>", "<|fim_middle|>", "<|endoftext|>", "<|file_sep|>", "\n\n"]],
        ])
        guard let out = j["response"] as? String else { throw CompleteError.badReply }
        guard !out.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw CompleteError.empty }
        return out
    }

    static func chat(system: String, user: String, wanted: String = chatModel) async throws -> String {
        let j = try await post("api/chat", [
            "model": try await resolve(wanted, chat: true), "stream": false,
            "messages": [["role": "system", "content": system], ["role": "user", "content": user]],
        ])
        guard let out = (j["message"] as? [String: Any])?["content"] as? String else { throw CompleteError.badReply }
        guard !out.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw CompleteError.empty }
        return out
    }
}
