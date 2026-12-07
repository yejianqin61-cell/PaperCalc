import Foundation

/// Explicit one-way activation of a local history replica for one account.
/// The caller must stop legacy writes before activation and never resume them
/// after a marker may have been created, including when activation throws.
public struct HistorySyncAccountActivation: Sendable {
    public enum Failure: Error, Equatable {
        case invalidConfiguration, overlappingPaths, invalidIntent, unsupportedIntentVersion(Int), missingActivatedState
    }
    private struct IntentHeader: Decodable { let version: Int }
    private struct Intent: Codable {
        let version: Int
        let account: String
        let replicaPath: String
        let completed: Bool
    }
    private var intentURL: URL { markerURL.appendingPathExtension("account-intent") }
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
            var intent = try readIntent()
            if let existing = intent {
                guard existing.account == backend.boundAccountIdentifier else { throw HistorySyncAccountBindingStore.Failure.accountMismatch }
                guard existing.replicaPath == canonical(replicaURL) else { throw HistorySyncAccountBindingStore.Failure.replicaChanged }
                if existing.completed && !markerExists { throw Failure.missingActivatedState }
            }
            if !markerExists && bindingExists && intent == nil {
                // A binding without its marker or an unfinished intent may be lost activated state.
                throw Failure.missingActivatedState
            }
            if bindingExists {
                try binding.verify(accountIdentifier: backend.boundAccountIdentifier)
            } else if markerExists && (intent == nil || intent?.completed == true) {
                // Without an unfinished intent, a missing binding is never recreated.
                throw HistorySyncAccountBindingStore.Failure.notInitialized
            }
            if !markerExists && intent == nil {
                let pending = Intent(version: 1, account: backend.boundAccountIdentifier, replicaPath: canonical(replicaURL), completed: false)
                try writeIntent(pending)
                intent = pending
            }
            let activation = HistorySyncActivation(legacyURL: legacyURL, identityURL: identityURL, replicaURL: replicaURL, markerURL: markerURL)
            _ = try activation.activateAfterQuiescingLegacyWrites()
            if !bindingExists { try binding.initialize(accountIdentifier: backend.boundAccountIdentifier) }
            if let existing = intent, !existing.completed {
                try writeIntent(Intent(version: 1, account: existing.account, replicaPath: existing.replicaPath, completed: true))
            }
            let deviceID = try HistorySyncDeviceIdentity(fileURL: identityURL).loadOrCreate()
            return try HistorySyncAccountSession.openExisting(replicaURL: replicaURL, bindingURL: bindingURL, deviceID: deviceID, provider: provider, backend: backend)
        }
        try await checkAccount()
        return session
    }

    private func canonical(_ url: URL) -> String { url.standardizedFileURL.resolvingSymlinksInPath().path }

    private func readIntent() throws -> Intent? {
        try HistorySyncFileLock.validateDataPath(intentURL)
        guard FileManager.default.fileExists(atPath: intentURL.path) else { return nil }
        let file = try FileHandle(forReadingFrom: intentURL)
        defer { try? file.close() }
        let data = try file.read(upToCount: 4097) ?? Data()
        guard data.count <= 4096 else { throw Failure.invalidIntent }
        let decoder = JSONDecoder()
        let header = try decoder.decode(IntentHeader.self, from: data)
        guard header.version == 1 else { throw Failure.unsupportedIntentVersion(header.version) }
        let value = try decoder.decode(Intent.self, from: data)
        guard !value.account.isEmpty, value.account.utf8.count <= 256, !value.replicaPath.isEmpty else { throw Failure.invalidIntent }
        return value
    }

    private func writeIntent(_ intent: Intent) throws {
        try Task<Never, Never>.checkCancellation()
        let data = try JSONEncoder().encode(intent)
        guard data.count <= 4096 else { throw Failure.invalidConfiguration }
        try data.write(to: intentURL, options: .atomic)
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
        let paths = values + [lock(identityURL), lock(replicaURL), lock(bootstrap), lock(markerURL), lock(bindingURL), accountCoordination, lock(accountCoordination), intentURL, lock(intentURL)]
        guard try HistorySyncPathValidation.areDistinct(paths) else { throw Failure.overlappingPaths }
    }
}
