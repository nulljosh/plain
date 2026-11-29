// Chat about the open file or the selection with the model picked in AI Settings (LLM.swift).
// "Write into document" puts each reply straight in at the cursor.
// ponytail: no streaming, one request at a time, no persistence. Add if needed.

import SwiftUI
import Foundation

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
    @State private var settings = false
    @AppStorage("agentWrites") private var writing = false
    @FocusState private var typing: Bool

    var body: some View {
        VStack(spacing: 0) {
            if messages.isEmpty && error == nil {
                ContentUnavailableView {
                    Label(writing ? "Write with AI" : "Ask about this file", systemImage: "sparkles")
                } description: {
                    Text(writing ? "Say what you want and it goes in at the cursor. Only the code lands in the file."
                                 : "It reads the file, or just your selection. Turn on Write into document to have it type for you.")
                }
                .frame(maxHeight: .infinity)
            }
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
                                        Text(msg.text.contains("```") ? LLM.insertable(msg.text) : msg.text)
                                            .font(msg.text.contains("```") ? .system(.callout, design: .monospaced) : nil)
                                            .textSelection(.enabled)
                                            .padding(8)
                                            .background(.gray.opacity(0.2))
                                            .cornerRadius(6)
                                        Button("Insert at Cursor", systemImage: "text.insert") { insert(LLM.insertable(msg.text)) }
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

            HStack {
                Toggle("Write into document", isOn: $writing)
                    .toggleStyle(.switch).controlSize(.mini).font(.caption).fixedSize()
                    .help("Put each reply in at the cursor")
                Spacer()
                Text(LLM.provider == .automatic ? "Automatic" : LLM.model.isEmpty ? LLM.provider.title : LLM.model)
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                Button { settings = true } label: { Image(systemName: "gearshape") }
                    .buttonStyle(.borderless).help("AI Settings")
            }
            .padding(.horizontal, 8).padding(.top, 6)

            HStack(spacing: 8) {
                TextField(writing ? "Describe what to write..." : "Message...", text: $input)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(send)   // Return sends (issue 21)
                    .focused($typing)
                    .disabled(sending)

                Button(action: send) {
                    Image(systemName: sending ? "ellipsis" : "paperplane.fill")
                }
                .disabled(sending || input.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(8)
        }
        .sheet(isPresented: $settings) { LLMSettingsView() }
        .onAppear { typing = true }   // the AI button lands you in the prompt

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
                let reply = try await LLM.chat(text, context: context)
                if writing { insert(LLM.insertable(reply)) }
                messages.append(Message(text: reply.trimmingCharacters(in: .whitespaces), isUser: false))
            } catch {
                self.error = (error as? LocalizedError)?.errorDescription ?? "Failed to get response"
            }
        }
    }
}
