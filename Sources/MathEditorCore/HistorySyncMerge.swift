import Foundation

/// Each change must use a counter greater than every version of this record
/// already observed by its originating device, including remote versions.
public struct HistorySyncVersion: Codable, Equatable, Sendable {
    public let counter: UInt64
    public let deviceID: UUID

    public init(counter: UInt64, deviceID: UUID) {
        self.counter = counter
        self.deviceID = deviceID
    }
}

/// A nil entry is a tombstone. Tombstones must be retained until an external
/// synchronization protocol can prove all replicas have observed them.
public struct HistorySyncRecord: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let version: HistorySyncVersion
    public let entry: CalculationHistoryEntry?

    public init(id: UUID, version: HistorySyncVersion, entry: CalculationHistoryEntry?) {
        self.id = id
        self.version = version
        self.entry = entry
    }
}

/// Deterministic version-ordered merge; equal counters are ordered by device UUID.
/// Identical versions with different contents indicate corrupted or reused IDs.
public enum HistorySyncMerge {
    public enum Failure: Error, Equatable { case invalidVersion, mismatchedIdentifier, invalidEntry, conflictingVersion }
    private struct VersionKey: Hashable {
        let id: UUID
        let counter: UInt64
        let deviceID: UUID
    }

    public static func merge(_ left: [HistorySyncRecord], _ right: [HistorySyncRecord]) throws -> [HistorySyncRecord] {
        var records: [UUID: HistorySyncRecord] = [:]
        var seen: [VersionKey: HistorySyncRecord] = [:]
        for record in left + right {
            try Task<Never, Never>.checkCancellation()
            guard record.version.counter > 0 else { throw Failure.invalidVersion }
            guard record.entry == nil || record.entry?.id == record.id else { throw Failure.mismatchedIdentifier }
            if let entry = record.entry {
                guard CalculationHistoryStore.validBindings(entry.variableBindings),
                      entry.approximateValue.map({ ApproximateLiteral($0) != nil }) ?? true else { throw Failure.invalidEntry }
            }
            let key = VersionKey(id: record.id, counter: record.version.counter, deviceID: record.version.deviceID)
            if let previous = seen[key], previous != record { throw Failure.conflictingVersion }
            seen[key] = record
            guard let existing = records[record.id] else { records[record.id] = record; continue }
            if existing.version == record.version {
                guard existing == record else { throw Failure.conflictingVersion }
            } else if precedes(existing.version, record.version) {
                records[record.id] = record
            }
        }
        return records.values.sorted { $0.id.uuidString < $1.id.uuidString }
    }

    private static func precedes(_ left: HistorySyncVersion, _ right: HistorySyncVersion) -> Bool {
        left.counter == right.counter ? left.deviceID.uuidString < right.deviceID.uuidString : left.counter < right.counter
    }
}
