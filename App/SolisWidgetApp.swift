import SwiftUI

@main
struct SolisWidgetApp: App {
    var body: some Scene {
        WindowGroup("Solis Widget") {
            SettingsView()
                .frame(minWidth: 440, minHeight: 340)
        }
        .windowResizability(.contentSize)
    }
}
