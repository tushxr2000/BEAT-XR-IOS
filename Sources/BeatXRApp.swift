import SwiftUI

@main
struct BeatXRApp: App {
    @StateObject private var player = AudioPlayerManager()
    @StateObject private var vault = OfflineVault()
    @StateObject private var lang = LanguageManager()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(player)
                .environmentObject(vault)
                .environmentObject(lang)
        }
    }
}
