import Foundation

/// Supplies the currently active cloud account's opaque stable identifier.
/// Returning nil means that account access is unavailable.
public protocol HistorySyncAccountProvider: Sendable {
    func currentAccountIdentifier() async throws -> String?
}

/// A backend must remain bound to this account for its entire lifetime. It must
/// never route operations to a different account after sign-in changes.
public protocol HistorySyncAccountBoundCASBackend: HistorySyncCASBackend {
    var boundAccountIdentifier: String { get }
}

/// Checks account availability before and after each operation on an already
/// account-bound backend. A post-write failure can mean the write committed.
/// The caller must provide the binding for the same replica used by its coordinator.
public struct HistorySyncAccountScopedBackend: HistorySyncCASBackend {
    public enum Failure: Error, Equatable { case invalidConfiguration, accountUnavailable, accountChanged }
    private let account: String
    private let provider: any HistorySyncAccountProvider
    private let backend: any HistorySyncAccountBoundCASBackend
    private let binding: HistorySyncAccountBindingStore

    public init(provider: any HistorySyncAccountProvider, backend: any HistorySyncAccountBoundCASBackend, binding: HistorySyncAccountBindingStore) throws {
        let identifier = backend.boundAccountIdentifier
        guard !identifier.isEmpty, identifier.utf8.count <= 256 else { throw Failure.invalidConfiguration }
        self.account = identifier
        self.provider = provider
        self.backend = backend
        self.binding = binding
    }

    public func read() async throws -> HistorySyncCASSnapshot {
        try await checkAccount()
        let result = try await backend.read()
        try await checkAccount()
        return result
    }

    public func compareAndSwap(expectedRevision: String?, records: [HistorySyncRecord]) async throws -> Bool {
        try await checkAccount()
        let result = try await backend.compareAndSwap(expectedRevision: expectedRevision, records: records)
        try await checkAccount()
        return result
    }

    private func checkAccount() async throws {
        try Task<Never, Never>.checkCancellation()
        let current = try await provider.currentAccountIdentifier()
        try Task<Never, Never>.checkCancellation()
        guard let current, !current.isEmpty else { throw Failure.accountUnavailable }
        guard current == account else { throw Failure.accountChanged }
        try binding.verify(accountIdentifier: account)
        try Task<Never, Never>.checkCancellation()
    }
}
