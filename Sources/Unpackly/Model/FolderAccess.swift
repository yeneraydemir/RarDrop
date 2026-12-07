import AppKit
import Foundation

/// App Sandbox support.
///
/// A sandboxed app may only touch files the user handed to it (Finder, drag & drop, open panel)
/// and folders it was explicitly granted. To extract next to an archive, or to read the other
/// parts of a multi-volume set, Unpackly asks once for access to that folder and remembers it
/// with a security-scoped bookmark. The Downloads folder is covered by an entitlement.
@MainActor
final class FolderAccess {
    static let shared = FolderAccess()

    private let defaultsKey = "folderAccessBookmarks"
    private var granted: [URL] = []
    /// Folders the user already declined in this session (don't nag twice).
    private var declined = Set<String>()

    private init() {}

    /// Re-opens every remembered folder. Call once at launch.
    func restore() {
        let stored = UserDefaults.standard.array(forKey: defaultsKey) as? [Data] ?? []
        var refreshed: [Data] = []
        for data in stored {
            var stale = false
            guard let url = try? URL(resolvingBookmarkData: data, options: [.withSecurityScope],
                                     relativeTo: nil, bookmarkDataIsStale: &stale) else { continue }
            if url.startAccessingSecurityScopedResource() { granted.append(url) }
            if stale, let fresh = try? url.bookmarkData(options: [.withSecurityScope]) {
                refreshed.append(fresh)
            } else {
                refreshed.append(data)
            }
        }
        UserDefaults.standard.set(refreshed, forKey: defaultsKey)
    }

    /// Remembers a folder the user picked in an open panel.
    func remember(_ url: URL) {
        guard let data = try? url.bookmarkData(options: [.withSecurityScope]) else { return }
        var stored = UserDefaults.standard.array(forKey: defaultsKey) as? [Data] ?? []
        stored.append(data)
        UserDefaults.standard.set(Array(stored.suffix(50)), forKey: defaultsKey)
        if url.startAccessingSecurityScopedResource() { granted.append(url) }
    }

    /// Forgets every remembered folder (Settings → Reset folder access).
    func forgetAll() {
        for url in granted { url.stopAccessingSecurityScopedResource() }
        granted.removeAll()
        declined.removeAll()
        UserDefaults.standard.removeObject(forKey: defaultsKey)
    }

    var rememberedFolders: [URL] { granted }

    /// True when files can be created in `folder` (probes with a real write).
    func canWrite(_ folder: URL) -> Bool {
        let probe = folder.appendingPathComponent(".unpackly-probe-\(UUID().uuidString)")
        guard FileManager.default.createFile(atPath: probe.path, contents: Data()) else { return false }
        try? FileManager.default.removeItem(at: probe)
        return true
    }

    /// True when the folder's contents can be listed (needed for multi-volume sets).
    func canRead(_ folder: URL) -> Bool {
        (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) != nil
    }

    /// Asks the user to grant access to `folder`. Returns true if access is now available.
    @discardableResult
    func requestAccess(to folder: URL, reason: String, needsWrite: Bool) -> Bool {
        let check = { needsWrite ? self.canWrite(folder) : self.canRead(folder) }
        if check() { return true }
        guard !declined.contains(folder.path) else { return false }

        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = false
        panel.allowsMultipleSelection = false
        panel.directoryURL = folder
        panel.message = reason
        panel.prompt = String(localized: "Allow Access")

        guard panel.runModal() == .OK, let chosen = panel.url else {
            declined.insert(folder.path)
            return false
        }
        remember(chosen)
        return check()
    }
}
