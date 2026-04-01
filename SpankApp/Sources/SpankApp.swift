// SpankApp — macOS menu bar app for the spank CLI tool.
// Targets Apple Silicon (arm64) only.

import SwiftUI
import AppKit

@main
struct SpankMenuBarApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings { EmptyView() }
    }
}
