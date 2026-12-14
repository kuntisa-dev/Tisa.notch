import Foundation

/// One capture session shared by visible tabs. A new first client always
/// receives a new token, even if a previous permission prompt is still open.
final class CameraClients: @unchecked Sendable {
    private let lock = NSLock()
    private var clients = Set<UUID>()
    private var token: UUID?

    func join(_ id: UUID) -> UUID? {
        lock.withLock {
            clients.insert(id)
            guard token == nil else { return nil }
            token = UUID()
            return token
        }
    }

    func accepts(_ request: UUID) -> Bool { lock.withLock { token == request } }

    /// A nil client hands the camera to the standalone photo booth.
    func leave(_ id: UUID?) -> Bool {
        lock.withLock {
            if let id { clients.remove(id) } else { clients.removeAll() }
            guard clients.isEmpty, token != nil else { return false }
            token = nil
            return true
        }
    }
}
