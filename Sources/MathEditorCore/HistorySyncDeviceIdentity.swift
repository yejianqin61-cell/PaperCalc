import Foundation

/// Stores one installation identity. The caller must choose a device-local path
/// that cannot be copied to another active device through backup or sync.
/// Access uses an advisory lock shared by cooperating processes.
public final class HistorySyncDeviceIdentity: @unchecked Sendable {
    public enum Failure: Error, Equatable { case unsupportedVersion(Int) }
    private struct Header: Decodable { let version: Int }
    private struct Archive: Codable { let version: Int; let deviceID: UUID }
    private static let lock = NSLock()
    private let fileURL: URL

    public init(fileURL: URL) { self.fileURL = fileURL }

    public func loadOrCreate() throws -> UUID {
        try Self.lock.withLock {
            try HistorySyncFileLock.withLock(for: fileURL) {
                if FileManager.default.fileExists(atPath: fileURL.path) {
                    let data = try Data(contentsOf: fileURL)
                    let decoder = JSONDecoder()
                    let header = try decoder.decode(Header.self, from: data)
                    guard header.version == 1 else { throw Failure.unsupportedVersion(header.version) }
                    return try decoder.decode(Archive.self, from: data).deviceID
                }
                let id = UUID()
                let data = try JSONEncoder().encode(Archive(version: 1, deviceID: id))
                try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                try data.write(to: fileURL, options: .atomic)
                return id
            }
        }
    }
}
