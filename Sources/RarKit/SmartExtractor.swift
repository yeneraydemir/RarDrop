import Foundation

/// How the extracted items are placed in the destination folder.
public enum SubfolderPolicy: String, Sendable, CaseIterable, Identifiable {
    /// Create a folder only when the archive has more than one top-level item (like The Unarchiver).
    case smart
    /// Always create a folder named after the archive.
    case always
    /// Put the items directly into the destination folder.
    case never

    public var id: String { rawValue }
}

/// Extracts into a hidden temporary folder first, then moves the result into place.
/// Nothing in the destination is ever overwritten: name clashes get " 2", " 3", … like Finder.
/// A cancelled or failed extraction leaves the destination untouched.
public enum SmartExtractor {

    public static func extract(
        _ url: URL,
        into destination: URL,
        policy: SubfolderPolicy = .smart,
        password: String? = nil,
        selection: Set<String>? = nil,
        progress: (@Sendable (ExtractionProgress) -> Bool)? = nil
    ) throws -> ExtractionReport {
        let fm = FileManager.default
        try fm.createDirectory(at: destination, withIntermediateDirectories: true)

        let staging = destination.appendingPathComponent(".unpackly-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: staging, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: staging) }

        let result = try RarArchive.extract(url, to: staging, password: password,
                                            selection: selection, progress: progress)

        let topLevel = try fm.contentsOfDirectory(at: staging, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent != ".DS_Store" }

        let output: URL
        switch policy {
        case .never:
            var moved: [URL] = []
            for item in topLevel {
                let target = uniqueURL(destination.appendingPathComponent(item.lastPathComponent))
                try fm.moveItem(at: item, to: target)
                moved.append(target)
            }
            output = moved.count == 1 ? moved[0] : destination

        case .smart where topLevel.count == 1:
            let target = uniqueURL(destination.appendingPathComponent(topLevel[0].lastPathComponent))
            try fm.moveItem(at: topLevel[0], to: target)
            output = target

        case .smart, .always:
            let folderName = RarVolumes.baseName(of: url)
            let target = uniqueURL(destination.appendingPathComponent(folderName, isDirectory: true))
            try fm.moveItem(at: staging, to: target)
            output = target
        }

        return ExtractionReport(outputURL: output, extractedFiles: result.files,
                                extractedBytes: result.bytes, volumes: result.volumes)
    }

    /// `name.ext` → `name 2.ext`, `name 3.ext`, … until the path is free.
    public static func uniqueURL(_ url: URL) -> URL {
        let fm = FileManager.default
        var isDirectory: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDirectory) else { return url }
        let directory = url.deletingLastPathComponent()
        // Folders like "Photos.2024" have no real extension.
        let ext = isDirectory.boolValue ? "" : url.pathExtension
        let stem = ext.isEmpty ? url.lastPathComponent : url.deletingPathExtension().lastPathComponent
        var index = 2
        while true {
            let name = ext.isEmpty ? "\(stem) \(index)" : "\(stem) \(index).\(ext)"
            let candidate = directory.appendingPathComponent(name)
            if !fm.fileExists(atPath: candidate.path) { return candidate }
            index += 1
        }
    }
}
