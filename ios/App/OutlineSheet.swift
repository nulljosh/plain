import SwiftUI

/// Headings or symbols; tap one and the editor jumps there.
struct OutlineSheet: View {
    let items: [OutlineItem]
    let jump: (Int) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if items.isEmpty {
                    ContentUnavailableView("Nothing to outline", systemImage: "list.bullet.indent",
                                           description: Text("Headings show up in Markdown, functions and types in code."))
                } else {
                    List(items) { item in
                        Button { dismiss(); jump(item.line) } label: {
                            HStack {
                                Text(item.title).fontWeight(item.level == 0 ? .semibold : .regular)
                                    .padding(.leading, CGFloat(item.level) * 16)
                                Spacer()
                                Text("\(item.line)").foregroundStyle(.secondary).monospacedDigit()
                            }
                        }
                        .foregroundStyle(.primary)
                    }
                    .accessibilityIdentifier("outlineList")
                }
            }
            .navigationTitle("Outline")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true)
            #endif
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}
