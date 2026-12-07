import Foundation

/// Persistent account binding for one local replica. Initialize only during an
/// explicit sync activation; normal operations must use verify and never create
/// a missing binding. The caller controls both containing directories.
public final class HistorySyncAccountBindingStore: @unchecked Sendable {
    public enum Failure: Error, Equatable {
        case invalidConfiguration, overlappingPaths, notInitialized, unsupportedVersion(Int), invalidArchive, replicaChanged, accountMismatch
    }
    private struct Header: Decodable { let version: Int }
    private struct Archive: Codable { let version: Int; let account: String; let replicaPath: String }
    private let bindingURL: URL
    private let replicaURL: URL
    private let maximumBytes = 4096

    public init(bindingURL: URL, replicaURL: URL) throws {
        guard bindingURL.isFileURL, replicaURL.isFileURL else { throw Failure.invalidConfiguration }
        self.bindingURL = bindingURL
        self.replicaURL = replicaURL
        try validatePaths()
    }

    /// Explicit first-time activation; a different existing account is never replaced.
    public func initialize(accountIdentifier: String) throws {
        try validateAccount(accountIdentifier)
        try validatePaths()
        try HistorySyncFileLock.withLock(for: bindingURL) {
            if FileManager.default.fileExists(atPath: bindingURL.path) {
                try verifyUnlocked(accountIdentifier)
                return
            }
            let data = try JSONEncoder().encode(Archive(version: 1, account: accountIdentifier, replicaPath: canonical(replicaURL)))
            guard data.count <= maximumBytes else { throw Failure.invalidConfiguration }
            try data.write(to: bindingURL, options: .atomic)
        }
    }

    /// Does not create missing state or silently rebind after account changes.
    public func verify(accountIdentifier: String) throws {
        try validateAccount(accountIdentifier)
        try validatePaths()
        try HistorySyncFileLock.withLock(for: bindingURL) { try verifyUnlocked(accountIdentifier) }
    }

    private func verifyUnlocked(_ accountIdentifier: String) throws {
        guard FileManager.default.fileExists(atPath: bindingURL.path) else { throw Failure.notInitialized }
        let file = try FileHandle(forReadingFrom: bindingURL)
        defer { try? file.close() }
        let data = try file.read(upToCount: maximumBytes + 1) ?? Data()
        guard data.count <= maximumBytes else { throw Failure.invalidArchive }
        let decoder = JSONDecoder()
        let header = try decoder.decode(Header.self, from: data)
        guard header.version == 1 else { throw Failure.unsupportedVersion(header.version) }
        let archive = try decoder.decode(Archive.self, from: data)
        guard !archive.account.isEmpty, archive.account.utf8.count <= 256, !archive.replicaPath.isEmpty else { throw Failure.invalidArchive }
        guard archive.replicaPath == canonical(replicaURL) else { throw Failure.replicaChanged }
        guard archive.account == accountIdentifier else { throw Failure.accountMismatch }
    }

    private func validateAccount(_ identifier: String) throws {
        guard !identifier.isEmpty, identifier.utf8.count <= 256 else { throw Failure.invalidConfiguration }
    }
    private func canonical(_ url: URL) -> String { url.standardizedFileURL.resolvingSymlinksInPath().path }
    private func validatePaths() throws {
        try HistorySyncFileLock.validateDataPath(bindingURL)
        try HistorySyncFileLock.validateDataPath(replicaURL)
        func lockURL(_ url: URL) -> URL { url.deletingLastPathComponent().appendingPathComponent(url.lastPathComponent + ".sync-lock") }
        guard try HistorySyncPathValidation.areDistinct([bindingURL, replicaURL, lockURL(bindingURL), lockURL(replicaURL)]) else { throw Failure.overlappingPaths }
    }
}
