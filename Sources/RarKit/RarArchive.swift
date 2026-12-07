import Foundation
import CUnrar

/// Reads and extracts RAR archives (RAR 1.5 – RAR 7, including RAR5,
/// encrypted and multi-volume archives) using the official UnRAR library.
///
/// All methods are synchronous and thread-safe per call; run them off the main thread.
public enum RarArchive {

    /// UnRAR keeps some process-wide state (its error handler), so archive
    /// operations are serialised. Recursive because `extract` calls `list`.
    private static let unrarLock = NSRecursiveLock()

    /// Version of the bundled UnRAR DLL API.
    public static var unrarAPIVersion: Int { Int(cunrar_dll_version()) }

    // MARK: - Listing

    /// Reads the archive headers and returns its contents.
    public static func list(_ url: URL, password: String? = nil) throws -> RarArchiveInfo {
        unrarLock.lock(); defer { unrarLock.unlock() }
        let first = RarVolumes.firstVolume(for: url)
        let session = Session(password: password)
        let (handle, flags) = try open(first, mode: CUNRAR_MODE_LIST, session: session)
        defer { cunrar_close(handle) }

        var entries: [RarEntry] = []
        var seen = Set<String>()
        var entry = CUnrarEntry()
        while true {
            let result = cunrar_read_header(handle, &entry)
            if result == Int32(CUNRAR_END_ARCHIVE.rawValue) { break }
            if result != Int32(CUNRAR_OK.rawValue) { throw session.error(for: result, encrypted: true) }

            let item = makeEntry(entry)
            if !item.path.isEmpty, seen.insert(item.path).inserted {
                entries.append(item)
            }
            let skip = cunrar_process(handle, CUNRAR_OP_SKIP, nil)
            if skip != Int32(CUNRAR_OK.rawValue) {
                throw session.error(for: skip, encrypted: item.isEncrypted)
            }
        }

        return RarArchiveInfo(
            url: first,
            entries: entries,
            isSolid: flags.isSolid != 0,
            isMultiVolume: flags.isVolume != 0,
            hasEncryptedHeaders: flags.hasEncryptedHeaders != 0,
            hasRecoveryRecord: flags.hasRecoveryRecord != 0,
            isLocked: flags.isLocked != 0,
            volumes: flags.isVolume != 0 ? RarVolumes.allVolumes(startingAt: first) : [first]
        )
    }

    // MARK: - Extraction

    /// Extracts the archive into `directory`, keeping the stored folder structure.
    ///
    /// - Parameters:
    ///   - selection: archive paths to extract. Folders include everything below them. `nil` extracts everything.
    ///   - progress: called regularly (throttled). Return `false` to cancel.
    /// - Returns: the volumes read during extraction.
    @discardableResult
    public static func extract(
        _ url: URL,
        to directory: URL,
        password: String? = nil,
        selection: Set<String>? = nil,
        progress: (@Sendable (ExtractionProgress) -> Bool)? = nil
    ) throws -> (files: Int, bytes: UInt64, volumes: [URL]) {
        unrarLock.lock(); defer { unrarLock.unlock() }
        let first = RarVolumes.firstVolume(for: url)

        // Work out the totals first so progress can be shown in bytes.
        let info = try list(first, password: password)
        let wanted = info.files.filter { Self.isSelected($0.path, selection) }
        let totalBytes = wanted.reduce(UInt64(0)) { $0 + $1.size }

        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let session = Session(password: password)
        session.progressHandler = progress
        session.progress = ExtractionProgress(completedBytes: 0, totalBytes: totalBytes, currentFile: "",
                                              filesCompleted: 0, totalFiles: wanted.count)
        session.volumes = [first]

        let (handle, _) = try open(first, mode: CUNRAR_MODE_EXTRACT, session: session)
        defer { cunrar_close(handle) }

        let destination = directory.path
        var entry = CUnrarEntry()
        var completed = Set<String>()

        while true {
            if session.isCancelled { throw RarError.cancelled }
            let result = cunrar_read_header(handle, &entry)
            if result == Int32(CUNRAR_END_ARCHIVE.rawValue) { break }
            if result != Int32(CUNRAR_OK.rawValue) { throw session.error(for: result, encrypted: true) }

            let item = makeEntry(entry)
            let shouldExtract = Self.isSelected(item.path, selection)

            if shouldExtract && !item.isDirectory {
                session.progress.currentFile = item.path
                session.report(force: true)
            }

            let op = shouldExtract ? CUNRAR_OP_EXTRACT : CUNRAR_OP_SKIP
            let processed = destination.withCString { cunrar_process(handle, op, $0) }
            if processed != Int32(CUNRAR_OK.rawValue) {
                if session.isCancelled { throw RarError.cancelled }
                throw session.error(for: processed, encrypted: item.isEncrypted, file: item.path)
            }

            if shouldExtract && !item.isDirectory && completed.insert(item.path).inserted {
                session.progress.filesCompleted = completed.count
                session.report(force: true)
            }
        }

        session.progress.completedBytes = totalBytes
        session.report(force: true)
        return (completed.count, totalBytes, session.volumes)
    }

    /// Verifies every file's checksum without writing anything to disk.
    public static func test(_ url: URL, password: String? = nil) throws {
        unrarLock.lock(); defer { unrarLock.unlock() }
        let first = RarVolumes.firstVolume(for: url)
        let session = Session(password: password)
        let (handle, _) = try open(first, mode: CUNRAR_MODE_EXTRACT, session: session)
        defer { cunrar_close(handle) }
        var entry = CUnrarEntry()
        while true {
            let result = cunrar_read_header(handle, &entry)
            if result == Int32(CUNRAR_END_ARCHIVE.rawValue) { break }
            if result != Int32(CUNRAR_OK.rawValue) { throw session.error(for: result, encrypted: true) }
            let item = makeEntry(entry)
            let tested = cunrar_process(handle, CUNRAR_OP_TEST, nil)
            if tested != Int32(CUNRAR_OK.rawValue) {
                throw session.error(for: tested, encrypted: item.isEncrypted, file: item.path)
            }
        }
    }

    // MARK: - Helpers

    static func isSelected(_ path: String, _ selection: Set<String>?) -> Bool {
        guard let selection else { return true }
        if selection.contains(path) { return true }
        var parent = (path as NSString).deletingLastPathComponent
        while !parent.isEmpty {
            if selection.contains(parent) { return true }
            parent = (parent as NSString).deletingLastPathComponent
        }
        return false
    }

    private static func open(_ url: URL, mode: CUnrarOpenMode, session: Session)
        throws -> (OpaquePointer, CUnrarArchiveFlags) {
        guard FileManager.default.isReadableFile(atPath: url.path) else { throw RarError.cannotOpen }

        var callbacks = CUnrarCallbacks()
        callbacks.context = Unmanaged.passUnretained(session).toOpaque()
        callbacks.onData = { context, count in
            let session = Unmanaged<Session>.fromOpaque(context!).takeUnretainedValue()
            return session.didProcess(bytes: count) ? 0 : 1
        }
        callbacks.onPassword = { context, buffer, size in
            let session = Unmanaged<Session>.fromOpaque(context!).takeUnretainedValue()
            return session.providePassword(into: buffer!, size: Int(size)) ? 1 : 0
        }
        callbacks.onVolume = { context, path, missing in
            let session = Unmanaged<Session>.fromOpaque(context!).takeUnretainedValue()
            let volume = path.map { String(cString: $0) } ?? ""
            return session.volumeChanged(volume, missing: missing != 0) ? 1 : 0
        }

        var flags = CUnrarArchiveFlags()
        var result: Int32 = 0
        // `withExtendedLifetime` keeps the session alive while UnRAR may call back into it.
        let handle = withExtendedLifetime(session) {
            url.path.withCString { cunrar_open($0, mode, &callbacks, &flags, &result) }
        }
        guard let handle else {
            throw session.error(for: result, encrypted: true)
        }
        return (handle, flags)
    }

    private static func makeEntry(_ e: CUnrarEntry) -> RarEntry {
        var path = e.path.map { String(cString: $0) } ?? ""
        path = path.replacingOccurrences(of: "\\", with: "/")
        while path.hasSuffix("/") { path.removeLast() }
        return RarEntry(
            path: path,
            packedSize: e.packedSize,
            size: e.unpackedSize,
            modified: e.modifiedUnix != 0 ? Date(timeIntervalSince1970: TimeInterval(e.modifiedUnix)) : nil,
            isDirectory: e.isDirectory != 0,
            isEncrypted: e.isEncrypted != 0,
            isLink: e.isLink != 0,
            crc: e.crc
        )
    }
}

/// Mutable state shared with the UnRAR callbacks for one archive operation.
final class Session: @unchecked Sendable {
    let password: String?
    var passwordRequests = 0
    var isCancelled = false
    var missingVolume: String?
    var volumes: [URL] = []
    var progress = ExtractionProgress(completedBytes: 0, totalBytes: 0, currentFile: "", filesCompleted: 0, totalFiles: 0)
    var progressHandler: (@Sendable (ExtractionProgress) -> Bool)?
    private var lastReport: UInt64 = 0

    init(password: String?) {
        self.password = (password?.isEmpty ?? true) ? nil : password
    }

    func didProcess(bytes: Int64) -> Bool {
        if bytes > 0 { progress.completedBytes += UInt64(bytes) }
        report(force: false)
        return !isCancelled
    }

    func report(force: Bool) {
        guard let progressHandler else { return }
        let now = DispatchTime.now().uptimeNanoseconds
        if !force && now &- lastReport < 50_000_000 { return }   // ~20 updates per second
        lastReport = now
        if !progressHandler(progress) { isCancelled = true }
    }

    func providePassword(into buffer: UnsafeMutablePointer<CChar>, size: Int) -> Bool {
        passwordRequests += 1
        guard let password, passwordRequests <= 2 else { return false }
        let bytes = Array(password.utf8CString)
        guard bytes.count <= size else { return false }
        bytes.withUnsafeBufferPointer { buffer.update(from: $0.baseAddress!, count: bytes.count) }
        return true
    }

    func volumeChanged(_ path: String, missing: Bool) -> Bool {
        if missing {
            missingVolume = (path as NSString).lastPathComponent
            return false
        }
        let url = URL(fileURLWithPath: path)
        if !volumes.contains(url) { volumes.append(url) }
        return !isCancelled
    }

    func error(for code: Int32, encrypted: Bool, file: String? = nil) -> RarError {
        if isCancelled { return .cancelled }
        if let missingVolume { return .missingVolume(missingVolume) }
        switch UInt32(code) {
        case CUNRAR_MISSING_PASSWORD.rawValue:
            return password == nil ? .passwordRequired : .wrongPassword
        case CUNRAR_BAD_PASSWORD.rawValue:
            return password == nil ? .passwordRequired : .wrongPassword
        case CUNRAR_BAD_DATA.rawValue:
            // Old RAR formats can't tell a wrong password from a checksum error.
            if encrypted && password != nil { return .wrongPassword }
            if encrypted && password == nil && passwordRequests > 0 { return .passwordRequired }
            return .damaged(file: file)
        case CUNRAR_BAD_ARCHIVE.rawValue, CUNRAR_UNKNOWN_FORMAT.rawValue:
            return .notAnArchive
        case CUNRAR_EOPEN.rawValue:
            return .cannotOpen
        case CUNRAR_ECREATE.rawValue:
            return .cannotCreate(file: file)
        case CUNRAR_EWRITE.rawValue:
            return .writeFailed
        case CUNRAR_EREAD.rawValue:
            return .readFailed
        case CUNRAR_NO_MEMORY.rawValue:
            return .outOfMemory
        case CUNRAR_LARGE_DICT.rawValue, CUNRAR_EREFERENCE.rawValue:
            return .unsupported
        case CUNRAR_ECLOSE.rawValue:
            return .damaged(file: file)
        default:
            return .unknown(code)
        }
    }
}
