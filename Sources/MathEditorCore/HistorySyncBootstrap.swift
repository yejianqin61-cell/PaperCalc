import Foundation

/// Explicit initialization only. Callers must choose device-local identity
/// storage that is not copied to a different active device by backup or sync.
public enum HistorySyncBootstrap {
    public enum Failure: Error, Equatable { case nonFileURL, overlappingPaths, missingIdentity }
    public struct Result: Sendable {
        public let store: HistorySyncReplicaStore
        public let imported: HistorySyncReplicaStore.ImportResult
    }

    public static func prepare(legacyURL: URL, identityURL: URL, replicaURL: URL) throws -> Result {
        guard [legacyURL, identityURL, replicaURL].allSatisfy(\.isFileURL) else { throw Failure.nonFileURL }
        let bootstrapURL = identityURL.appendingPathExtension("bootstrap")
        func lockURL(_ url: URL) -> URL {
            url.deletingLastPathComponent().appendingPathComponent(url.lastPathComponent + ".sync-lock")
        }
        // Do not allow a data file to alias another data file or a lock file.
        let paths = [legacyURL, identityURL, replicaURL, lockURL(identityURL), lockURL(replicaURL), lockURL(bootstrapURL)]
            .map { $0.standardizedFileURL.resolvingSymlinksInPath().path }
        guard Set(paths).count == paths.count else { throw Failure.overlappingPaths }
        let legacy = CalculationHistoryStore(fileURL: legacyURL)
        _ = try legacy.load()
        return try HistorySyncFileLock.withLock(for: bootstrapURL) {
            let manager = FileManager.default
            if manager.fileExists(atPath: replicaURL.path) && !manager.fileExists(atPath: identityURL.path) {
                throw Failure.missingIdentity
            }
            let deviceID = try HistorySyncDeviceIdentity(fileURL: identityURL).loadOrCreate()
            let store = HistorySyncReplicaStore(fileURL: replicaURL, deviceID: deviceID)
            // Validate an existing replica even if the legacy history is empty.
            _ = try store.snapshot()
            let imported = try store.importLegacy(from: legacy)
            try store.ensureInitialized()
            return Result(store: store, imported: imported)
        }
    }
}
