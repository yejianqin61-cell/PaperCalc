import Foundation

/// Explicit one-way activation of a local history replica for one account.
/// The caller must stop legacy writes before activation and never resume them
/// after a marker may have been created, including when activation throws.
public struct HistorySyncAccountActivation: Sendable {
    public enum Failure: Error, Equatable { case invalidConfiguration, overlappingPaths }
    private let legacyURL: URL
    private let identityURL: URL
    private let replicaURL: URL
    private let markerURL: URL
    private let bindingURL: URL
    private let provider: any HistorySyncAccountProvider
    private let backend: any HistorySyncAccountBoundCASBackend

    public init(legacyURL: URL, identityURL: URL, replicaURL: URL, markerURL: URL, bindingURL: URL,
                provider: any HistorySyncAccountProvider, backend: any HistorySyncAccountBoundCASBackend) {
        self.legacyURL = legacyURL
        self.identityURL = identityURL
        self.replicaURL = replicaURL
        self.markerURL = markerURL
        self.bindingURL = bindingURL
        self.provider = provider
        self.backend = backend
    }

    /// Creates local state only after the account check. It never contacts the
    /// remote backend. A failure can leave a marker or binding for safe recovery.
    public func activateAfterQuiescingLegacyWrites() async throws -> HistorySyncAccountSession {
        try validatePaths()
        try await checkAccount()
        let coordinationURL = markerURL.appendingPathExtension("account-activation")
        let session = try HistorySyncFileLock.withLock(for: coordinationURL) {
            try validatePaths()
            let binding = try HistorySyncAccountBindingStore(bindingURL: bindingURL, replicaURL: replicaURL)
            let markerExists = FileManager.default.fileExists(atPath: markerURL.path)
            let bindingExists = FileManager.default.fileExists(atPath: bindingURL.path)
            if markerExists || bindingExists {
                // An existing marker with missing binding is not automatically rebound.
                try binding.verify(accountIdentifier: backend.boundAccountIdentifier)
            }
            let activation = HistorySyncActivation(legacyURL: legacyURL, identityURL: identityURL, replicaURL: replicaURL, markerURL: markerURL)
            _ = try activation.activateAfterQuiescingLegacyWrites()
            if !bindingExists { try binding.initialize(accountIdentifier: backend.boundAccountIdentifier) }
            let deviceID = try HistorySyncDeviceIdentity(fileURL: identityURL).loadOrCreate()
            return try HistorySyncAccountSession.openExisting(replicaURL: replicaURL, bindingURL: bindingURL, deviceID: deviceID, provider: provider, backend: backend)
        }
        try await checkAccount()
        return session
    }

    private func checkAccount() async throws {
        let expected = backend.boundAccountIdentifier
        guard !expected.isEmpty, expected.utf8.count <= 256 else { throw Failure.invalidConfiguration }
        try Task<Never, Never>.checkCancellation()
        let current = try await provider.currentAccountIdentifier()
        try Task<Never, Never>.checkCancellation()
        guard let current, !current.isEmpty else { throw HistorySyncAccountScopedBackend.Failure.accountUnavailable }
        guard current == expected else { throw HistorySyncAccountScopedBackend.Failure.accountChanged }
    }

    private func validatePaths() throws {
        let values = [legacyURL, identityURL, replicaURL, markerURL, bindingURL]
        guard values.allSatisfy(\.isFileURL) else { throw Failure.invalidConfiguration }
        func lock(_ url: URL) -> URL { url.deletingLastPathComponent().appendingPathComponent(url.lastPathComponent + ".sync-lock") }
        let bootstrap = identityURL.appendingPathExtension("bootstrap")
        let accountCoordination = markerURL.appendingPathExtension("account-activation")
        let paths = values + [lock(identityURL), lock(replicaURL), lock(bootstrap), lock(markerURL), lock(bindingURL), accountCoordination, lock(accountCoordination)]
        guard try HistorySyncPathValidation.areDistinct(paths) else { throw Failure.overlappingPaths }
    }
}
