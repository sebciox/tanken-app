import SwiftUI

@main
struct SpritCheckApp: App {
    @State private var model = StationsViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(model)
        }
    }
}
