import AppleClient
import Domain
import SwiftData
import SwiftUI

@main
struct DaddyCoachApp: App {
    @State private var session: AppSession
    private let container: ModelContainer

    init() {
        let container = (try? PersistenceSchema.makeContainer(inMemory: UITestLaunchPolicy.isEnabled())) ?? (try! PersistenceSchema.makeContainer(inMemory: true))
        self.container = container
        if let scenario = UITestLaunchPolicy.scenario() {
            _session = State(initialValue: UITestFixture.makeSession(scenario: scenario))
        } else {
            _session = State(initialValue: AppSession(container: container))
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView(session: session)
        }
        .modelContainer(container)
    }
}
