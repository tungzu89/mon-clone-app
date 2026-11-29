import SwiftUI

@main
struct MonCloneApp: App {
    @StateObject private var store = ProfileStore()
    @StateObject private var cache = WebViewCache()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .environmentObject(cache)
        }
    }
}
