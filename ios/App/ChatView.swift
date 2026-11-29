// Chat about the open file. Apple's on-device model first; a Mac without Apple Intelligence asks Ollama on localhost.
// ponytail: no streaming, one request at a time, no persistence. Add if needed.

import SwiftUI
import Foundation
import FoundationModels

struct Message: Identifiable {
    let id = UUID()
    let text: String
    let isUser: Bool
}

struct ChatView: View {
    @Binding var document: TextDocument
    /// The editor's selection, read when a message is sent; nil when nothing is selected.
    var selection: () -> String? = { nil }
    /// Puts a reply at the caret, replacing the selection.
    var insert: (String) -> Void = { _ in }
    @State private var messages: [Message] = []
    @State private var input = ""
    @State private var sending = false
    @State private var error: String?

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(messages) { msg in
                            HStack(spacing: 8) {
                                if msg.isUser {
                                    Spacer()
                                    Text(msg.text)
                                        .padding(8)
                                        .background(.blue)
                                        .foregroundStyle(.white)
                                        .cornerRadius(6)
                                } else {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(msg.text)
                                            .textSelection(.enabled)
                                            .padding(8)
                                            .background(.gray.opacity(0.2))
                                            .cornerRadius(6)
                                        Button("Insert at Cursor", systemImage: "text.insert") { insert(msg.text) }
                                            .font(.caption)
                                            .buttonStyle(.borderless)
                                    }
                                    Spacer()
                                }
                            }
                            .id(msg.id)
                        }
                        if let error {
                            Text(error)
                                .font(.caption)
                                .foregroundStyle(.red)
                                .padding(8)
                        }
                    }
                    .padding(8)
                }
                .onChange(of: messages.count) { proxy.scrollTo(messages.last?.id) }
            }

            Divider()

            HStack(spacing: 8) {
                TextField("Message...", text: $input)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(send)   // Return sends (issue 21)
                    .disabled(sending)

                Button(action: send) {
                    Image(systemName: sending ? "ellipsis" : "paperplane.fill")
                }
                .disabled(sending || input.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(8)
        }
        #if os(macOS)
        .frame(minHeight: 120, maxHeight: 300)
        #endif
    }

    private func send() {
        let text = input.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        input = ""
        messages.append(Message(text: text, isUser: true))
        error = nil
        sending = true

        Task {
            defer { sending = false }
            do {
                let ext = document.type.preferredFilenameExtension ?? "txt"
                let context = if let sel = selection(), !sel.isEmpty {
                    "Selected text from a .\(ext) file:\n\n\(sel.prefix(6000))"
                } else {
                    "Current .\(ext) file:\n\n\(document.text.prefix(4000))"
                }
                #if os(iOS)
                let reply = try await Self.onDevice(context: context, question: text)
                #else
                let reply: String
                if case .available = SystemLanguageModel.default.availability {
                    reply = try await Self.onDevice(context: context, question: text)
                } else {
                    do { reply = try await Complete.chat(system: Self.instructions, user: context + "\n\nQuestion: " + text) }
                    catch CompleteError.offline { throw Unavailable() }
                }
                #endif
                messages.append(Message(text: reply.trimmingCharacters(in: .whitespaces), isUser: false))
            } catch {
                self.error = (error as? LocalizedError)?.errorDescription ?? "Failed to get response"
            }
        }
    }

    static let instructions = "You help with the file open in a plain text editor. Answer briefly and plainly."

    struct Unavailable: LocalizedError {
        #if os(iOS)
        var errorDescription: String? { "Chat needs Apple Intelligence turned on in Settings." }
        #else
        var errorDescription: String? { "Chat needs Apple Intelligence (System Settings) or Ollama (ollama.com) running." }
        #endif
    }

    static func onDevice(context: String, question: String) async throws -> String {
        guard case .available = SystemLanguageModel.default.availability else { throw Unavailable() }
        let session = LanguageModelSession(instructions: instructions)
        return try await session.respond(to: context + "\n\nQuestion: " + question).content
    }
}
