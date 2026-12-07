import Foundation

/// A local, cooperating-process CAS backend for integration and development.
/// It is not a network or iCloud transport and assumes a local filesystem.
public final class HistorySyncFileCASBackend: HistorySyncCASBackend, @unchecked Sendable {
    public enum Failure: Error, Equatable { case invalidConfiguration, unsupportedVersion(Int), duplicateIdentifier, capacityExceeded }
    private struct Header: Decodable { let version: Int }
    private struct Archive: Codable { let version: Int; let revision: UUID; let records: [HistorySyncRecord] }
    private let fileURL: URL
    private let maxArchiveBytes: Int

    public init(fileURL: URL, maxArchiveBytes: Int = 2_000_000) throws {
        guard fileURL.isFileURL, (1...10_000_000).contains(maxArchiveBytes) else { throw Failure.invalidConfiguration }
        self.fileURL = fileURL
        self.maxArchiveBytes = maxArchiveBytes
    }

    public func read() async throws -> HistorySyncCASSnapshot {
        try Task<Never, Never>.checkCancellation()
        try HistorySyncFileLock.validateDataPath(fileURL)
        return try readUnlocked()
    }

    public func compareAndSwap(expectedRevision: String?, records: [HistorySyncRecord]) async throws -> Bool {
        let normalized = try HistorySyncMerge.merge([], records)
        return try HistorySyncFileLock.withLock(for: fileURL) {
            let current = try readUnlocked()
            guard current.revision == expectedRevision else { return false }
            var revision = UUID()
            while revision.uuidString == current.revision { revision = UUID() }
            let archive = Archive(version: 1, revision: revision, records: normalized)
            let data = try JSONEncoder().encode(archive)
            guard data.count <= maxArchiveBytes else { throw Failure.capacityExceeded }
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: fileURL, options: .atomic)
            return true
        }
    }

    private func readUnlocked() throws -> HistorySyncCASSnapshot {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return HistorySyncCASSnapshot(revision: nil, records: []) }
        let file = try FileHandle(forReadingFrom: fileURL)
        defer { try? file.close() }
        let data = try file.read(upToCount: maxArchiveBytes + 1) ?? Data()
        guard data.count <= maxArchiveBytes else { throw Failure.capacityExceeded }
        let decoder = JSONDecoder()
        let header = try decoder.decode(Header.self, from: data)
        guard header.version == 1 else { throw Failure.unsupportedVersion(header.version) }
        let archive = try decoder.decode(Archive.self, from: data)
        guard Set(archive.records.map(\.id)).count == archive.records.count else { throw Failure.duplicateIdentifier }
        let records = try HistorySyncMerge.merge([], archive.records)
        return HistorySyncCASSnapshot(revision: archive.revision.uuidString, records: records)
    }
}
