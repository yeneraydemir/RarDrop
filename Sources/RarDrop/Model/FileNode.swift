import Foundation
import RarKit

/// A node of the archive's folder tree, used by the contents table.
struct FileNode: Identifiable, Hashable, Sendable {
    let id: String          // full path inside the archive
    let name: String
    let isDirectory: Bool
    let size: UInt64
    let packedSize: UInt64
    let modified: Date?
    let isEncrypted: Bool
    var children: [FileNode]?
    var fileCount: Int

    /// Builds a sorted tree (folders first, Finder-like name order). Folders that are only
    /// implied by file paths are created as well.
    static func tree(from entries: [RarEntry]) -> [FileNode] {
        final class Builder {
            var name: String
            var path: String
            var entry: RarEntry?
            var isDirectory: Bool
            var children: [String: Builder] = [:]
            init(name: String, path: String, isDirectory: Bool) {
                self.name = name; self.path = path; self.isDirectory = isDirectory
            }
            func node() -> FileNode {
                if !isDirectory {
                    return FileNode(id: path, name: name, isDirectory: false,
                                    size: entry?.size ?? 0, packedSize: entry?.packedSize ?? 0,
                                    modified: entry?.modified, isEncrypted: entry?.isEncrypted ?? false,
                                    children: nil, fileCount: 1)
                }
                let kids = children.values.map { $0.node() }.sorted(by: FileNode.finderOrder)
                return FileNode(id: path, name: name, isDirectory: true,
                                size: kids.reduce(0) { $0 + $1.size },
                                packedSize: kids.reduce(0) { $0 + $1.packedSize },
                                modified: entry?.modified, isEncrypted: entry?.isEncrypted ?? false,
                                children: kids, fileCount: kids.reduce(0) { $0 + $1.fileCount })
            }
        }

        let root = Builder(name: "", path: "", isDirectory: true)
        for entry in entries {
            let parts = entry.path.split(separator: "/").map(String.init)
            guard !parts.isEmpty else { continue }
            var current = root
            var path = ""
            for (index, part) in parts.enumerated() {
                path = path.isEmpty ? part : path + "/" + part
                let isLast = index == parts.count - 1
                let isDir = isLast ? entry.isDirectory : true
                if let existing = current.children[part] {
                    if isLast { existing.entry = entry; existing.isDirectory = existing.isDirectory || isDir }
                    current = existing
                } else {
                    let child = Builder(name: part, path: path, isDirectory: isDir)
                    if isLast { child.entry = entry }
                    current.children[part] = child
                    current = child
                }
            }
        }
        return root.children.values.map { $0.node() }.sorted(by: finderOrder)
    }

    /// Flat list of files whose name matches `query`.
    static func search(_ query: String, in entries: [RarEntry]) -> [FileNode] {
        entries
            .filter { !$0.isDirectory && $0.path.localizedCaseInsensitiveContains(query) }
            .map { FileNode(id: $0.path, name: $0.name, isDirectory: false, size: $0.size,
                            packedSize: $0.packedSize, modified: $0.modified, isEncrypted: $0.isEncrypted,
                            children: nil, fileCount: 1) }
            .sorted(by: finderOrder)
    }

    static func finderOrder(_ a: FileNode, _ b: FileNode) -> Bool {
        if a.isDirectory != b.isDirectory { return a.isDirectory }
        return a.name.localizedStandardCompare(b.name) == .orderedAscending
    }

    var parentPath: String { (id as NSString).deletingLastPathComponent }
}
