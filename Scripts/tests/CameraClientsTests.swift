import Foundation

@main
struct CameraClientsTests {
    static func main() {
        let clients = CameraClients()
        let first = UUID(), second = UUID()
        let delayed = clients.join(first)!
        precondition(clients.leave(first))
        precondition(!clients.accepts(delayed), "A late permission result must be ignored")

        let reopened = clients.join(first)!
        precondition(!clients.accepts(delayed) && clients.accepts(reopened))
        precondition(clients.join(first) == nil && clients.join(second) == nil)
        precondition(!clients.leave(first) && clients.accepts(reopened), "Second tab still visible")
        precondition(clients.leave(second) && !clients.accepts(reopened))

        let active = clients.join(first)!
        precondition(clients.leave(nil) && !clients.accepts(active), "Standalone handoff invalidates all tabs")
        precondition(!clients.leave(first), "Duplicate close must be harmless")
        print("Camera client lifecycle passed")
    }
}
