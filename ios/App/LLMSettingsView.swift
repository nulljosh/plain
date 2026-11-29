// AI Settings: which model answers the Agent and writes at the cursor. Keys go to the Keychain.

import SwiftUI

struct LLMSettingsView: View {
    @AppStorage("llmProvider") private var provider = LLMProvider.automatic.rawValue
    @AppStorage("llmModel") private var model = ""
    @AppStorage("llmBaseURL") private var baseURL = "http://localhost:1234/v1"
    @State private var key = ""
    @Environment(\.dismiss) private var dismiss

    private var picked: LLMProvider { LLMProvider(rawValue: provider) ?? .automatic }

    var body: some View {
        NavigationStack {
            Form {
                Picker("Model from", selection: $provider) {
                    ForEach(LLMProvider.allCases) { Text($0.title).tag($0.rawValue) }
                }
                if picked == .claude || picked == .custom || picked == .ollama {
                    TextField("Model", text: $model, prompt: Text(picked.defaultModel.isEmpty ? "model name" : picked.defaultModel))
                        .autocorrectionDisabled()
                }
                if picked == .custom {
                    TextField("Base URL", text: $baseURL, prompt: Text("http://localhost:1234/v1"))
                        .autocorrectionDisabled()
                }
                if picked.needsKey {
                    SecureField(picked == .custom ? "API key (optional)" : "API key", text: $key)
                }
                Section {
                    Text(note).font(.footnote).foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)
            .navigationTitle("AI Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { if picked.needsKey { Keychain.set(key, for: picked.rawValue) }; dismiss() }
                }
            }
            .onAppear(perform: loadKey)
            .onChange(of: provider) { model = ""; loadKey() }
        }
        #if os(macOS)
        .frame(width: 460, height: 340)
        #endif
    }

    private func loadKey() { key = picked.needsKey ? (Keychain.get(picked.rawValue) ?? "") : "" }

    private var note: String {
        switch picked {
        case .automatic: "Apple Intelligence when it's on, otherwise Ollama on this Mac."
        case .apple: "Runs on this device. Nothing leaves it."
        case .ollama: "Runs on this Mac through Ollama (ollama.com)."
        case .claude: "Sends the file or selection to Anthropic. Get a key at console.anthropic.com."
        case .custom: "Any server with an OpenAI-style /chat/completions: LM Studio, llama.cpp, OpenRouter or your own."
        }
    }
}
