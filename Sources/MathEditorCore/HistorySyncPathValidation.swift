import Foundation

/// The caller must keep the containing directories under its control while
/// using these paths; this preflight cannot prevent later external replacement.
enum HistorySyncPathValidation {
    private struct FileID: Hashable {
        let device: UInt64
        let inode: UInt64
    }

    static func areDistinct(_ urls: [URL]) throws -> Bool {
        let paths = urls.map { $0.standardizedFileURL.resolvingSymlinksInPath().path }
        guard Set(paths).count == paths.count else { return false }
        var seen: Set<FileID> = []
        for path in paths where FileManager.default.fileExists(atPath: path) {
            let attributes = try FileManager.default.attributesOfItem(atPath: path)
            guard let device = attributes[.systemNumber] as? NSNumber,
                  let inode = attributes[.systemFileNumber] as? NSNumber else { return false }
            guard seen.insert(FileID(device: device.uint64Value, inode: inode.uint64Value)).inserted else { return false }
        }
        return true
    }
}
