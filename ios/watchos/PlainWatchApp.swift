import SwiftUI

@main
struct PlainWatchApp: App {
    var body: some Scene {
        WindowGroup {
            GlanceView(title: "Plain", empty: "In Plain on your iPhone, open a file and choose Send to Apple Watch.", tint: .cyan)
        }
    }
}
