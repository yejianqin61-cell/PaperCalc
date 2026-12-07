import Foundation

/// Constructs a sync coordinator and binding from the same existing replica.
/// The caller must retain stable device identity and control the directories.
public struct HistorySyncAccountSession: Sendable {
    public enum Failure: Error, Equatable { case missingReplica }
    public let store: HistorySyncReplicaStore
    public let coordinator: HistorySyncCoordinator

    private init(store: HistorySyncReplicaStore, coordinator: HistorySyncCoordinator) {
        self.store = store
        self.coordinator = coordinator
    }

    /// Reopens an explicitly initialized binding and replica without creating
    /// missing data files. Local access remains available while the account is offline.
    public static func openExisting(replicaURL: URL, bindingURL: URL, deviceID: UUID,
                                    provider: any HistorySyncAccountProvider,
                                    backend: any HistorySyncAccountBoundCASBackend) throws -> HistorySyncAccountSession {
        let binding = try HistorySyncAccountBindingStore(bindingURL: bindingURL, replicaURL: replicaURL)
        let scoped = try HistorySyncAccountScopedBackend(provider: provider, backend: backend, binding: binding)
        try binding.verify(accountIdentifier: backend.boundAccountIdentifier)
        guard FileManager.default.fileExists(atPath: replicaURL.path) else { throw Failure.missingReplica }
        let store = HistorySyncReplicaStore(fileURL: replicaURL, deviceID: deviceID)
        _ = try store.snapshot()
        let transport = try HistorySyncCASTransport(backend: scoped)
        return HistorySyncAccountSession(store: store, coordinator: HistorySyncCoordinator(store: store, transport: transport))
    }
}
