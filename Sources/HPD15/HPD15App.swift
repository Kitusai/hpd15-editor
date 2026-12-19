import SwiftUI
import AppKit

@main
struct HPD15App: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = AppModel()

    init() {
        // Nécessaire quand l'exécutable est lancé par `swift run` : fenêtre au premier plan, menu visible.
        NSApplication.shared.setActivationPolicy(.regular)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    var body: some Scene {
        WindowGroup(L("Editeur HPD-15")) {
            ContentView()
                .environmentObject(model)
                .frame(minWidth: 1100, minHeight: 720)
                .preferredColorScheme(.dark)
        }
    }
}

/// Fermer la dernière fenêtre quitte l'application (pas de menu restant seul à l'écran).
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
