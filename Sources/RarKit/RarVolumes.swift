import Foundation

/// Helpers for recognising RAR files and multi-volume sets
/// (`name.part1.rar`, `name.part2.rar`, … and old-style `name.rar`, `name.r00`, `name.r01`, …).
public enum RarVolumes {

    /// True when the file looks like a RAR archive (by signature, falling back to the extension).
    public static func isRarArchive(_ url: URL) -> Bool {
        if hasRarSignature(url) { return true }
        let ext = url.pathExtension.lowercased()
        return ext == "rar" || isOldStyleVolumeExtension(ext)
    }

    /// Checks the `Rar!` magic bytes (RAR 1.5–4.x and RAR 5+).
    public static func hasRarSignature(_ url: URL) -> Bool {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return false }
        defer { try? handle.close() }
        guard let data = try? handle.read(upToCount: 8), data.count >= 7 else { return false }
        let bytes = [UInt8](data)
        return bytes[0] == 0x52 && bytes[1] == 0x61 && bytes[2] == 0x72 && bytes[3] == 0x21
            && bytes[4] == 0x1A && bytes[5] == 0x07 && (bytes[6] == 0x00 || bytes[6] == 0x01)
    }

    /// True for names that follow a multi-volume pattern (`.partN.rar`, `.r00`, …).
    public static func isVolumeName(_ url: URL) -> Bool {
        partMatch(url.lastPathComponent) != nil || isOldStyleVolumeExtension(url.pathExtension.lowercased())
    }

    /// For any part of a multi-volume set, returns the first volume if it exists next to it.
    public static func firstVolume(for url: URL) -> URL {
        let directory = url.deletingLastPathComponent()
        let name = url.lastPathComponent

        if let match = partMatch(name) {
            for width in Set([match.digits, 1, 2, 3, 4]).sorted() {
                let number = String(format: "%0\(width)d", 1)
                let candidate = directory.appendingPathComponent("\(match.base).part\(number).\(match.ext)")
                if FileManager.default.fileExists(atPath: candidate.path) { return candidate }
            }
            return url
        }

        let ext = url.pathExtension
        if isOldStyleVolumeExtension(ext.lowercased()) {
            let base = url.deletingPathExtension()
            for candidateExt in ["rar", "RAR", "Rar"] {
                let candidate = base.appendingPathExtension(candidateExt)
                if FileManager.default.fileExists(atPath: candidate.path) { return candidate }
            }
        }
        return url
    }

    /// True for `.partN.rar` where N > 1, or `.r00`/`.r01`… — i.e. a volume that is not the first.
    public static func isSecondaryVolume(_ url: URL) -> Bool {
        if let match = partMatch(url.lastPathComponent) { return match.number > 1 }
        return isOldStyleVolumeExtension(url.pathExtension.lowercased())
    }

    /// Lists all existing volumes of the set that starts at `first`, in order.
    public static func allVolumes(startingAt first: URL) -> [URL] {
        let directory = first.deletingLastPathComponent()
        var volumes = [first]

        if let match = partMatch(first.lastPathComponent) {
            var number = match.number + 1
            while true {
                let formatted = String(format: "%0\(match.digits)d", number)
                let next = directory.appendingPathComponent("\(match.base).part\(formatted).\(match.ext)")
                guard FileManager.default.fileExists(atPath: next.path) else { break }
                volumes.append(next)
                number += 1
            }
            return volumes
        }

        // Old naming: name.rar, name.r00, name.r01, … name.r99, name.s00, …
        let base = first.deletingPathExtension()
        let upper = first.pathExtension == first.pathExtension.uppercased() && first.pathExtension != ""
        var letter: Character = "r"
        var number = 0
        while letter <= "z" {
            var ext = String(format: "\(letter)%02d", number)
            if upper { ext = ext.uppercased() }
            let next = base.appendingPathExtension(ext)
            guard FileManager.default.fileExists(atPath: next.path) else { break }
            volumes.append(next)
            number += 1
            if number == 100 {
                number = 0
                letter = Character(UnicodeScalar(letter.unicodeScalars.first!.value + 1)!)
            }
        }
        return volumes
    }

    /// Removes secondary volumes when their first volume is also in the list,
    /// and maps lone secondary volumes to their first volume.
    public static func uniqueArchives(from urls: [URL]) -> [URL] {
        var result: [URL] = []
        var seen = Set<String>()
        for url in urls {
            let first = firstVolume(for: url).standardizedFileURL
            if seen.insert(first.path).inserted { result.append(first) }
        }
        return result
    }

    /// Archive name without `.rar` and `.partN` suffixes: `Movie.part01.rar` → `Movie`.
    public static func baseName(of url: URL) -> String {
        let name = url.lastPathComponent
        if let match = partMatch(name) { return match.base }
        let ext = url.pathExtension.lowercased()
        if ext == "rar" || isOldStyleVolumeExtension(ext) || ext == "exe" {
            return url.deletingPathExtension().lastPathComponent
        }
        return name
    }

    // MARK: - Private

    private struct PartMatch {
        let base: String
        let number: Int
        let digits: Int
        let ext: String
    }

    private static let partRegex = try! NSRegularExpression(pattern: #"^(.+)\.part(\d+)\.(rar)$"#, options: [.caseInsensitive])

    private static func partMatch(_ name: String) -> PartMatch? {
        let range = NSRange(name.startIndex..., in: name)
        guard let m = partRegex.firstMatch(in: name, range: range),
              let baseRange = Range(m.range(at: 1), in: name),
              let numRange = Range(m.range(at: 2), in: name),
              let extRange = Range(m.range(at: 3), in: name),
              let number = Int(name[numRange]) else { return nil }
        return PartMatch(base: String(name[baseRange]), number: number,
                         digits: name[numRange].count, ext: String(name[extRange]))
    }

    private static func isOldStyleVolumeExtension(_ ext: String) -> Bool {
        guard ext.count == 3, let first = ext.first, ("r"..."z").contains(first) else { return false }
        return ext.dropFirst().allSatisfy(\.isNumber)
    }
}
