import Foundation

/// Durable A–F values. Only exact bounded integer ratios are accepted.
public final class CalculationVariableStore: @unchecked Sendable {
    public enum Failure: Error, Equatable { case invalidName, invalidValue, unsupportedVersion(Int) }
    private struct Header: Decodable { let version: Int }
    private struct Archive: Codable { let version: Int; let values: [String: String] }
    private static let lock = NSLock()
    private let fileURL: URL
    public init(fileURL: URL) { self.fileURL = fileURL }

    public static func validName(_ name: String) -> Bool { ["A", "B", "C", "D", "E", "F"].contains(name) }
    public static func validValue(_ text: String) -> Bool {
        let unsigned = text.hasPrefix("-") ? String(text.dropFirst()) : text
        let parts = unsigned.split(separator: "/", omittingEmptySubsequences: false)
        return (1...2).contains(parts.count) && parts.allSatisfy { part in
            !part.isEmpty && part.utf8.count <= 128 && part.utf8.allSatisfy { (48...57).contains($0) }
        } && (parts.count == 1 || parts[1].utf8.contains { $0 != 48 })
    }
    public func load() throws -> [String: String] { try Self.lock.withLock { try loadUnlocked() } }
    public func set(_ name: String, value: String) throws {
        guard Self.validName(name) else { throw Failure.invalidName }
        guard Self.validValue(value) else { throw Failure.invalidValue }
        try Self.lock.withLock {
            var values = try loadUnlocked()
            values[name] = value
            try writeUnlocked(values)
        }
    }
    public func clear(_ name: String) throws {
        guard Self.validName(name) else { throw Failure.invalidName }
        try Self.lock.withLock {
            var values = try loadUnlocked()
            guard values.removeValue(forKey: name) != nil else { return }
            try writeUnlocked(values)
        }
    }
    private func loadUnlocked() throws -> [String: String] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return [:] }
        let data = try Data(contentsOf: fileURL)
        let decoder = JSONDecoder()
        let header = try decoder.decode(Header.self, from: data)
        guard header.version == 1 else { throw Failure.unsupportedVersion(header.version) }
        let archive = try decoder.decode(Archive.self, from: data)
        guard archive.values.allSatisfy({ Self.validName($0.key) && Self.validValue($0.value) }) else { throw Failure.invalidValue }
        return archive.values
    }
    private func writeUnlocked(_ values: [String: String]) throws {
        let data = try JSONEncoder().encode(Archive(version: 1, values: values))
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: fileURL, options: .atomic)
    }
}
