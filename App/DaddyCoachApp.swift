import AppleClient
import SwiftData
import SwiftUI

@main
struct DaddyCoachApp: App {
    @State private var session: AppSession
    private let container: ModelContainer

    init() {
        let container = (try? PersistenceSchema.makeContainer()) ?? (try! PersistenceSchema.makeContainer(inMemory: true))
        self.container = container
        _session = State(initialValue: AppSession(container: container))
    }

    var body: some Scene {
        WindowGroup {
            RootView(session: session)
        }
        .modelContainer(container)
    }
}
