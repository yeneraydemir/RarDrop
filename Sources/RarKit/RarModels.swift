import Foundation

/// A single file or folder stored in a RAR archive.
public struct RarEntry: Sendable, Hashable, Identifiable {
    public var id: String { path }
    /// Path inside the archive, always using `/` as separator.
    public let path: String
    public let packedSize: UInt64
    public let size: UInt64
    public let modified: Date?
    public let isDirectory: Bool
    public let isEncrypted: Bool
    public let isLink: Bool
    public let crc: UInt32

    public var name: String { (path as NSString).lastPathComponent }

    public init(path: String, packedSize: UInt64, size: UInt64, modified: Date?,
                isDirectory: Bool, isEncrypted: Bool, isLink: Bool = false, crc: UInt32 = 0) {
        self.path = path
        self.packedSize = packedSize
        self.size = size
        self.modified = modified
        self.isDirectory = isDirectory
        self.isEncrypted = isEncrypted
        self.isLink = isLink
        self.crc = crc
    }
}

/// Everything Unpackly knows about an archive after reading its headers.
public struct RarArchiveInfo: Sendable {
    public let url: URL
    public let entries: [RarEntry]
    public let isSolid: Bool
    public let isMultiVolume: Bool
    public let hasEncryptedHeaders: Bool
    public let hasRecoveryRecord: Bool
    public let isLocked: Bool
    public let volumes: [URL]

    public var files: [RarEntry] { entries.filter { !$0.isDirectory } }
    public var fileCount: Int { files.count }
    public var totalSize: UInt64 { files.reduce(0) { $0 + $1.size } }
    public var packedSize: UInt64 { files.reduce(0) { $0 + $1.packedSize } }
    public var isEncrypted: Bool { hasEncryptedHeaders || entries.contains { $0.isEncrypted } }

    /// Size on disk of all volumes together.
    public var archiveFileSize: UInt64 {
        volumes.reduce(0) { total, url in
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            return total + UInt64(size)
        }
    }
}

/// Progress report delivered while extracting.
public struct ExtractionProgress: Sendable {
    public var completedBytes: UInt64
    public var totalBytes: UInt64
    public var currentFile: String
    public var filesCompleted: Int
    public var totalFiles: Int

    public var fraction: Double {
        guard totalBytes > 0 else { return totalFiles > 0 ? Double(filesCompleted) / Double(totalFiles) : 0 }
        return min(1, Double(completedBytes) / Double(totalBytes))
    }
}

/// Summary of a finished extraction.
public struct ExtractionReport: Sendable {
    /// The folder created for the archive, or the single extracted item.
    public let outputURL: URL
    public let extractedFiles: Int
    public let extractedBytes: UInt64
    /// Every volume that was read (useful to move a whole multi-part set to the Trash).
    public let volumes: [URL]
}

public enum RarError: Error, Equatable, Sendable {
    case passwordRequired
    case wrongPassword
    case cancelled
    case missingVolume(String)
    case notAnArchive
    case damaged(file: String?)
    case cannotOpen
    case cannotCreate(file: String?)
    case writeFailed
    case readFailed
    case outOfMemory
    case unsupported
    case unknown(Int32)
}

extension RarError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .passwordRequired:
            return String(localized: "This archive is password protected.", bundle: .main)
        case .wrongPassword:
            return String(localized: "The password is incorrect.", bundle: .main)
        case .cancelled:
            return String(localized: "Extraction was cancelled.", bundle: .main)
        case .missingVolume(let name):
            return String(localized: "A part of the multi-volume archive is missing: \(name)", bundle: .main)
        case .notAnArchive:
            return String(localized: "This file is not a valid RAR archive.", bundle: .main)
        case .damaged(let file):
            if let file {
                return String(localized: "The archive is damaged (\(file)).", bundle: .main)
            }
            return String(localized: "The archive is damaged.", bundle: .main)
        case .cannotOpen:
            return String(localized: "The archive could not be opened.", bundle: .main)
        case .cannotCreate(let file):
            if let file {
                return String(localized: "Could not create file: \(file)", bundle: .main)
            }
            return String(localized: "Could not create a file in the destination folder.", bundle: .main)
        case .writeFailed:
            return String(localized: "Could not write to disk. Check free space and permissions.", bundle: .main)
        case .readFailed:
            return String(localized: "The archive could not be read.", bundle: .main)
        case .outOfMemory:
            return String(localized: "Not enough memory to extract this archive.", bundle: .main)
        case .unsupported:
            return String(localized: "This archive uses a format that is not supported.", bundle: .main)
        case .unknown(let code):
            return String(localized: "An unknown error occurred (code \(Int(code))).", bundle: .main)
        }
    }
}
