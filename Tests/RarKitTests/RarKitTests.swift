import Foundation
import Testing
@testable import RarKit

private func fixture(_ name: String) -> URL {
    Bundle.module.url(forResource: "Fixtures", withExtension: nil)!.appendingPathComponent(name)
}

private func tempDir() -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("RarKitTests-\(UUID().uuidString)")
    try! FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

private func files(in dir: URL) -> [String] {
    let root = dir.resolvingSymlinksInPath()
    let e = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey])!
    var out: [String] = []
    for case let url as URL in e where (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true {
        out.append(String(url.resolvingSymlinksInPath().path.dropFirst(root.path.count + 1)))
    }
    return out.sorted()
}

@Suite struct ListingTests {
    @Test func listsRar4() throws {
        let info = try RarArchive.list(fixture("Test Archive.rar"))
        #expect(info.fileCount == 3)
        #expect(Set(info.files.map(\.name)) == ["Test File A.txt", "Test File B.jpg", "Test File C.m4a"])
        #expect(info.totalSize > 0)
        #expect(!info.isEncrypted)
    }

    @Test func listsRar5() throws {
        let info = try RarArchive.list(fixture("Test Archive (RAR5).rar"))
        #expect(info.fileCount > 0)
    }

    @Test func listsUnicodeNames() throws {
        let info = try RarArchive.list(fixture("Ⓣest Ⓐrchive.rar"))
        #expect(info.files.contains { $0.name.contains("Ⓐ") })
    }

    @Test func listsFolders() throws {
        let info = try RarArchive.list(fixture("Folder Archive.rar"))
        #expect(info.files.contains { $0.path.contains("/") })
        #expect(!info.files.contains { $0.path.contains("\\") })
    }

    @Test func headerEncryptedNeedsPassword() throws {
        #expect(throws: RarError.passwordRequired) {
            try RarArchive.list(fixture("Test Archive (Header Password).rar"))
        }
        let info = try RarArchive.list(fixture("Test Archive (Header Password).rar"), password: "password")
        #expect(info.hasEncryptedHeaders)
        #expect(info.fileCount == 3)
    }

    @Test func headerEncryptedWrongPassword() throws {
        #expect(throws: RarError.wrongPassword) {
            try RarArchive.list(fixture("Test Archive (Header Password).rar"), password: "nope")
        }
    }

    @Test func notAnArchive() throws {
        let dir = tempDir()
        let bogus = dir.appendingPathComponent("bogus.rar")
        try Data("hello world, definitely not a rar".utf8).write(to: bogus)
        #expect(throws: RarError.notAnArchive) { try RarArchive.list(bogus) }
        #expect(!RarVolumes.hasRarSignature(bogus))
        #expect(RarVolumes.hasRarSignature(fixture("Test Archive.rar")))
    }
}

@Suite struct ExtractionTests {
    @Test func extractsRar4() throws {
        let dir = tempDir()
        let r = try RarArchive.extract(fixture("Test Archive.rar"), to: dir)
        #expect(r.files == 3)
        #expect(files(in: dir) == ["Test File A.txt", "Test File B.jpg", "Test File C.m4a"])
    }

    @Test func extractsRar5() throws {
        let dir = tempDir()
        try RarArchive.extract(fixture("Test Archive (RAR5).rar"), to: dir)
        #expect(!files(in: dir).isEmpty)
    }

    @Test func extractsEncryptedFiles() throws {
        let dir = tempDir()
        #expect(throws: RarError.passwordRequired) {
            try RarArchive.extract(fixture("Test Archive (Password).rar"), to: dir)
        }
        #expect(throws: RarError.wrongPassword) {
            try RarArchive.extract(fixture("Test Archive (Password).rar"), to: tempDir(), password: "wrong")
        }
        let ok = tempDir()
        try RarArchive.extract(fixture("Test Archive (Password).rar"), to: ok, password: "password")
        #expect(files(in: ok).count == 3)
    }

    @Test func extractsEncryptedRar5() throws {
        #expect(throws: RarError.wrongPassword) {
            try RarArchive.extract(fixture("Test Archive (RAR5, Password).rar"), to: tempDir(), password: "wrong")
        }
        let ok = tempDir()
        try RarArchive.extract(fixture("Test Archive (RAR5, Password).rar"), to: ok, password: "123")
        #expect(!files(in: ok).isEmpty)
    }

    @Test func extractsMultiVolumeFromAnyPart() throws {
        let third = fixture("multi.part3.rar")
        #expect(RarVolumes.isSecondaryVolume(third))
        #expect(RarVolumes.firstVolume(for: third).lastPathComponent == "multi.part1.rar")
        let info = try RarArchive.list(third)
        #expect(info.isMultiVolume)
        #expect(info.volumes.count == 6)

        let dir = tempDir()
        let r = try RarArchive.extract(third, to: dir)
        #expect(r.files == info.fileCount)
        #expect(r.volumes.count == 6)
        #expect(files(in: dir).count == info.fileCount)
    }

    @Test func extractsSelection() throws {
        let info = try RarArchive.list(fixture("Folder Archive.rar"))
        let firstFile = info.files[0]
        let dir = tempDir()
        let r = try RarArchive.extract(fixture("Folder Archive.rar"), to: dir, selection: [firstFile.path])
        #expect(r.files == 1)
        #expect(files(in: dir) == [firstFile.path])
    }

    @Test func detectsCorruption() throws {
        #expect(throws: RarError.self) {
            try RarArchive.extract(fixture("Modified CRC Archive.rar"), to: tempDir())
        }
    }

    @Test func reportsProgressAndCancels() throws {
        final class Box: @unchecked Sendable { var calls = 0; var last: ExtractionProgress? }
        let box = Box()
        try RarArchive.extract(fixture("Test Archive.rar"), to: tempDir()) { p in
            box.calls += 1; box.last = p; return true
        }
        #expect(box.calls > 0)
        #expect(box.last?.fraction == 1)
        #expect(box.last?.filesCompleted == 3)

        #expect(throws: RarError.cancelled) {
            try RarArchive.extract(fixture("Test Archive.rar"), to: tempDir()) { _ in false }
        }
    }
}

@Suite struct SmartExtractorTests {
    @Test func createsFolderForManyItems() throws {
        let dest = tempDir()
        let report = try SmartExtractor.extract(fixture("Test Archive.rar"), into: dest, policy: .smart)
        #expect(report.outputURL.lastPathComponent == "Test Archive")
        #expect(files(in: report.outputURL).count == 3)
        // No staging folder left behind.
        #expect(try FileManager.default.contentsOfDirectory(atPath: dest.path) == ["Test Archive"])

        let again = try SmartExtractor.extract(fixture("Test Archive.rar"), into: dest, policy: .smart)
        #expect(again.outputURL.lastPathComponent == "Test Archive 2")
    }

    @Test func singleItemGoesDirectly() throws {
        let dest = tempDir()
        let info = try RarArchive.list(fixture("Test Archive.rar"))
        let report = try SmartExtractor.extract(fixture("Test Archive.rar"), into: dest, policy: .smart,
                                                selection: [info.files[0].path])
        #expect(report.outputURL.lastPathComponent == info.files[0].name)
    }

    @Test func neverPolicyAvoidsOverwrite() throws {
        let dest = tempDir()
        _ = try SmartExtractor.extract(fixture("Test Archive.rar"), into: dest, policy: .never)
        _ = try SmartExtractor.extract(fixture("Test Archive.rar"), into: dest, policy: .never)
        let names = try FileManager.default.contentsOfDirectory(atPath: dest.path).sorted()
        #expect(names.count == 6)
        #expect(names.contains("Test File A 2.txt"))
    }

    @Test func cancelLeavesNothing() throws {
        let dest = tempDir()
        #expect(throws: RarError.cancelled) {
            try SmartExtractor.extract(fixture("Test Archive.rar"), into: dest) { _ in false }
        }
        #expect(try FileManager.default.contentsOfDirectory(atPath: dest.path).isEmpty)
    }

    @Test func baseNames() {
        #expect(RarVolumes.baseName(of: URL(fileURLWithPath: "/x/Movie.part01.rar")) == "Movie")
        #expect(RarVolumes.baseName(of: URL(fileURLWithPath: "/x/Photos 2024.rar")) == "Photos 2024")
        #expect(RarVolumes.baseName(of: URL(fileURLWithPath: "/x/old.r00")) == "old")
    }
}
