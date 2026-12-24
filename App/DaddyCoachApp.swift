import AppleClient
import SwiftData
import SwiftUI

@main
struct DaddyCoachApp: App {
    @State private var session = AppSession()
    private let container: ModelContainer

    init() {
        container = (try? PersistenceSchema.makeContainer()) ?? (try! PersistenceSchema.makeContainer(inMemory: true))
    }

    var body: some Scene {
        WindowGroup {
            RootView(session: session)
        }
        .modelContainer(container)
    }
}
