import SwiftUI

struct DescomprimirApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var model = SharedModel.instance

    var body: some Scene {
        WindowGroup {
            ContentView(model: model)
        }
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}

/// Single shared model so the app delegate (which receives "open file" events
/// from Finder) and the SwiftUI scene talk to the same state.
@MainActor
enum SharedModel {
    static let instance = AppModel()
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func application(_ application: NSApplication, open urls: [URL]) {
        guard let url = urls.first else { return }
        Task { @MainActor in
            SharedModel.instance.open(url: url)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}
