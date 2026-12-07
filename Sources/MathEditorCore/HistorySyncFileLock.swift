import Foundation
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

/// Advisory lock shared by cooperating processes using the same canonical path.
/// Keep the lock file in place: deleting it while in use breaks coordination.
enum HistorySyncFileLock {
    enum Failure: Error, Equatable { case overlappingPaths, symbolicLink }

    static func withLock<T>(for fileURL: URL, _ body: () throws -> T) throws -> T {
        try Task<Never, Never>.checkCancellation()
        // Atomic replacement through a file symlink can replace the link itself,
        // while a direct path would coordinate through a different lock.
        var metadata = stat()
        if lstat(fileURL.path, &metadata) == 0 {
            guard (metadata.st_mode & mode_t(S_IFMT)) != mode_t(S_IFLNK) else { throw Failure.symbolicLink }
        } else if errno != ENOENT {
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
        }
        let lockURL = fileURL.deletingLastPathComponent().appendingPathComponent(fileURL.lastPathComponent + ".sync-lock")
        guard try HistorySyncPathValidation.areDistinct([fileURL, lockURL]) else { throw Failure.overlappingPaths }
        try FileManager.default.createDirectory(at: lockURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let fd = open(lockURL.path, O_CREAT | O_RDWR | O_CLOEXEC, mode_t(0o600))
        guard fd >= 0 else { throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno)) }
        defer { _ = close(fd) }
        while flock(fd, LOCK_EX | LOCK_NB) != 0 {
            let error = errno
            guard error == EWOULDBLOCK || error == EINTR else { throw NSError(domain: NSPOSIXErrorDomain, code: Int(error)) }
            try Task<Never, Never>.checkCancellation()
            if error == EWOULDBLOCK { _ = usleep(10_000) }
        }
        defer { _ = flock(fd, LOCK_UN) }
        try Task<Never, Never>.checkCancellation()
        return try body()
    }
}
