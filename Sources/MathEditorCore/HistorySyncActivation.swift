import Foundation

/// One-way migration from legacy history to a local sync replica. The caller
/// must stop all legacy history writes before activation and never resume them
/// after activation; this type cannot coordinate arbitrary legacy writers.
public final class HistorySyncActivation: @unchecked Sendable {
    public enum Failure: Error, Equatable {
        case nonFileURL, overlappingPaths, notActivated, unsupportedVersion(Int), pathsChanged, missingFiles, identityMismatch
    }
    private struct Header: Decodable { let version: Int }
    private struct Marker: Codable {
        let version: Int
        let legacyPath: String
        let identityPath: String
        let replicaPath: String
        let deviceID: UUID
    }
    private let legacyURL: URL
    private let identityURL: URL
    private let replicaURL: URL
    private let markerURL: URL

    public init(legacyURL: URL, identityURL: URL, replicaURL: URL, markerURL: URL) {
        self.legacyURL = legacyURL
        self.identityURL = identityURL
        self.replicaURL = replicaURL
        self.markerURL = markerURL
    }

    /// The caller must quiesce legacy writes before calling this method.
    public func activateAfterQuiescingLegacyWrites() throws -> HistorySyncReplicaStore {
        try validatePaths()
        return try HistorySyncFileLock.withLock(for: markerURL) {
            if FileManager.default.fileExists(atPath: markerURL.path) { return try reopenUnlocked() }
            let prepared = try HistorySyncBootstrap.prepare(legacyURL: legacyURL, identityURL: identityURL, replicaURL: replicaURL)
            let deviceID = try HistorySyncDeviceIdentity(fileURL: identityURL).loadOrCreate()
            let marker = Marker(version: 1, legacyPath: canonical(legacyURL), identityPath: canonical(identityURL), replicaPath: canonical(replicaURL), deviceID: deviceID)
            let data = try JSONEncoder().encode(marker)
            try FileManager.default.createDirectory(at: markerURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: markerURL, options: .atomic)
            return prepared.store
        }
    }

    /// Reopen only after activation; failures never fall back to stale legacy data.
    public func reopen() throws -> HistorySyncReplicaStore {
        try validatePaths()
        return try HistorySyncFileLock.withLock(for: markerURL) { try reopenUnlocked() }
    }

    private func reopenUnlocked() throws -> HistorySyncReplicaStore {
        guard FileManager.default.fileExists(atPath: markerURL.path) else { throw Failure.notActivated }
        let data = try Data(contentsOf: markerURL)
        let decoder = JSONDecoder()
        let header = try decoder.decode(Header.self, from: data)
        guard header.version == 1 else { throw Failure.unsupportedVersion(header.version) }
        let marker = try decoder.decode(Marker.self, from: data)
        guard marker.legacyPath == canonical(legacyURL), marker.identityPath == canonical(identityURL), marker.replicaPath == canonical(replicaURL) else { throw Failure.pathsChanged }
        guard FileManager.default.fileExists(atPath: identityURL.path), FileManager.default.fileExists(atPath: replicaURL.path) else { throw Failure.missingFiles }
        let identity = try HistorySyncDeviceIdentity(fileURL: identityURL).loadOrCreate()
        guard identity == marker.deviceID else { throw Failure.identityMismatch }
        let store = HistorySyncReplicaStore(fileURL: replicaURL, deviceID: identity)
        _ = try store.snapshot()
        return store
    }

    private func canonical(_ url: URL) -> String { url.standardizedFileURL.resolvingSymlinksInPath().path }

    private func validatePaths() throws {
        guard [legacyURL, identityURL, replicaURL, markerURL].allSatisfy(\.isFileURL) else { throw Failure.nonFileURL }
        func lockURL(_ url: URL) -> URL { url.deletingLastPathComponent().appendingPathComponent(url.lastPathComponent + ".sync-lock") }
        let paths = [legacyURL, identityURL, replicaURL, markerURL, lockURL(identityURL), lockURL(replicaURL), lockURL(identityURL.appendingPathExtension("bootstrap")), lockURL(markerURL)]
        guard try HistorySyncPathValidation.areDistinct(paths) else { throw Failure.overlappingPaths }
    }
}
