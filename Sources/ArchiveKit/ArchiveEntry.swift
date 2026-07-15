import Foundation

public struct ArchiveEntry: Identifiable, Hashable {
    public var id: String { path }
    public let path: String
    public let uncompressedSize: Int64
    public let isDirectory: Bool
    public let isSymlink: Bool
    public let modified: Date

    public var displayName: String {
        (path as NSString).lastPathComponent
    }
}
