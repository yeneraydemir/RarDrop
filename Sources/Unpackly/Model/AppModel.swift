import AppKit
import Foundation
import Observation
import RarKit
import UniformTypeIdentifiers

/// Runs all UnRAR work on one serial background queue, so the main thread never blocks
/// and archives are processed one after another.
final class UnrarWorker: Sendable {
    private let queue = DispatchQueue(label: "app.unpackly.unrar", qos: .userInitiated)

    func run<T: Sendable>(_ work: @escaping @Sendable () throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            queue.async { continuation.resume(with: Result { try work() }) }
        }
    }
}

@MainActor
@Observable
final class AppModel {
    static let shared = AppModel()

    var items: [ArchiveItem] = []
    var selection: ArchiveItem.ID?
    var isDropTargeted = false

    private let worker = UnrarWorker()

    var selectedItem: ArchiveItem? { items.first { $0.id == selection } }
    var hasExtractableItems: Bool { items.contains { $0.phase == .ready } }
    var hasFinishedItems: Bool { items.contains { $0.phase == .done || $0.phase == .verified } }
    var activeCount: Int { items.filter { $0.phase == .extracting || $0.phase == .queued }.count }

    // MARK: - Opening

    /// Adds archives to the list. Folders are searched (one level) for RAR files.
    func open(_ urls: [URL], fromFinder: Bool = false) {
        var candidates: [URL] = []
        for url in urls {
            var isDirectory: ObjCBool = false
            if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), isDirectory.boolValue {
                let contents = (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)) ?? []
                candidates += contents.filter { RarVolumes.isRarArchive($0) && !RarVolumes.isSecondaryVolume($0) }
            } else {
                candidates.append(url)
            }
        }

        // In the sandbox, other parts of a multi-volume set are only readable with folder access.
        for folder in Set(candidates.filter(RarVolumes.isVolumeName).map { $0.deletingLastPathComponent() }) {
            FolderAccess.shared.requestAccess(
                to: folder,
                reason: String(localized: "Unpackly needs access to this folder to read all parts of the multi-volume archive."),
                needsWrite: false)
        }

        let autoExtract = fromFinder && Prefs.finderActionValue == .extract
        var lastAdded: ArchiveItem?
        for url in RarVolumes.uniqueArchives(from: candidates) {
            if let existing = items.first(where: { $0.url.standardizedFileURL == url.standardizedFileURL }) {
                lastAdded = existing
                if autoExtract, existing.canExtract { extract(existing) }
                continue
            }
            let item = ArchiveItem(url: url)
            item.extractWhenReady = autoExtract
            item.openedFromFinder = fromFinder
            items.append(item)
            lastAdded = item
            load(item)
        }
        if let lastAdded { selection = lastAdded.id }
    }

    func presentOpenPanel() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [UTType(filenameExtension: "rar") ?? .data, .data]
        panel.message = String(localized: "Choose RAR archives to open")
        panel.prompt = String(localized: "Open")
        if panel.runModal() == .OK {
            open(panel.urls)
        }
    }

    // MARK: - Reading

    func load(_ item: ArchiveItem, retriedForAccess: Bool = false) {
        item.phase = .loading
        let url = item.url
        let password = item.password
        Task {
            do {
                let info = try await worker.run { try RarArchive.list(url, password: password) }
                item.info = info
                item.tree = FileNode.tree(from: info.entries)
                item.phase = .ready
                if item.extractWhenReady {
                    item.extractWhenReady = false
                    extract(item)
                }
            } catch RarError.passwordRequired {
                item.phase = .locked(wrongPassword: false)
            } catch RarError.wrongPassword {
                item.phase = .locked(wrongPassword: true)
            } catch RarError.missingVolume(let name) where !retriedForAccess {
                // The part may exist but be outside the sandbox: ask for the folder and try again.
                let folder = item.url.deletingLastPathComponent()
                if FolderAccess.shared.requestAccess(
                    to: folder,
                    reason: String(localized: "Unpackly needs access to this folder to read all parts of the multi-volume archive."),
                    needsWrite: false) {
                    load(item, retriedForAccess: true)
                } else {
                    item.phase = .failed(RarError.missingVolume(name).localizedDescription)
                }
            } catch {
                item.phase = .failed(error.localizedDescription)
            }
        }
    }

    func unlock(_ item: ArchiveItem, password: String) {
        item.password = password
        if item.info != nil {
            // Headers were readable; only the file data is encrypted.
            extract(item, selection: pendingSelection[item.id] ?? nil)
        } else {
            load(item)
        }
    }

    // MARK: - Extracting

    /// Selection remembered while waiting for a password.
    private var pendingSelection: [ArchiveItem.ID: Set<String>?] = [:]

    func destination(for item: ArchiveItem) -> URL? {
        if let custom = item.customDestination { return custom }
        switch Prefs.destinationModeValue {
        case .nextToArchive:
            let folder = item.url.deletingLastPathComponent()
            let ok = FolderAccess.shared.requestAccess(
                to: folder,
                reason: String(localized: "Unpackly needs permission to save the extracted files in this folder."),
                needsWrite: true)
            return ok ? folder : nil
        case .custom:
            let folder = Prefs.customDestinationURL
            let ok = FolderAccess.shared.requestAccess(
                to: folder,
                reason: String(localized: "Unpackly needs permission to save the extracted files in this folder."),
                needsWrite: true)
            return ok ? folder : nil
        case .ask:
            return nil
        }
    }

    /// Default destination shown in the UI before extraction starts.
    func plannedDestination(for item: ArchiveItem) -> URL? {
        if let custom = item.customDestination { return custom }
        switch Prefs.destinationModeValue {
        case .nextToArchive: return item.url.deletingLastPathComponent()
        case .custom: return Prefs.customDestinationURL
        case .ask: return nil
        }
    }

    func chooseDestination(for item: ArchiveItem) {
        if let url = askForFolder(startingAt: plannedDestination(for: item) ?? item.url.deletingLastPathComponent()) {
            item.customDestination = url
        }
    }

    private func askForFolder(startingAt directory: URL) -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = directory
        panel.message = String(localized: "Choose where to extract the files")
        panel.prompt = String(localized: "Extract Here")
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        FolderAccess.shared.remember(url)
        return url
    }

    func extract(_ item: ArchiveItem, selection: Set<String>? = nil) {
        guard item.info != nil || item.phase == .ready else { return }
        guard !item.isBusy || item.phase == .loading else { return }

        guard let destination = destination(for: item)
                ?? askForFolder(startingAt: item.url.deletingLastPathComponent()) else { return }

        let url = item.url
        let password = item.password
        let policy = Prefs.subfolderPolicyValue
        let flag = item.cancelFlag
        flag.reset()
        item.phase = .queued
        item.report = nil
        item.progress = nil
        pendingSelection[item.id] = selection

        Task {
            do {
                let report = try await worker.run {
                    Task { @MainActor in
                        item.phase = .extracting
                        item.startedAt = Date()
                    }
                    return try SmartExtractor.extract(url, into: destination, policy: policy,
                                                      password: password, selection: selection) { progress in
                        Task { @MainActor in
                            item.progress = progress
                            AppModel.shared.updateDockBadge()
                        }
                        return !flag.isCancelled
                    }
                }
                item.report = report
                item.finishedAt = Date()
                item.phase = .done
                pendingSelection[item.id] = nil
                finished(item, report: report, wholeArchive: selection == nil)
            } catch RarError.passwordRequired {
                item.phase = .locked(wrongPassword: false)
            } catch RarError.wrongPassword {
                item.phase = .locked(wrongPassword: true)
            } catch RarError.cancelled {
                item.phase = .ready
                item.progress = nil
            } catch {
                item.phase = .failed(error.localizedDescription)
            }
            updateDockBadge()
        }
    }

    func cancel(_ item: ArchiveItem) {
        item.cancelFlag.cancel()
    }

    func extractAll() {
        for item in items where item.phase == .ready { extract(item) }
    }

    func verify(_ item: ArchiveItem) {
        guard item.canExtract else { return }
        let url = item.url
        let password = item.password
        item.phase = .testing
        Task {
            do {
                try await worker.run { try RarArchive.test(url, password: password) }
                item.phase = .verified
            } catch RarError.passwordRequired {
                item.phase = .locked(wrongPassword: false)
            } catch RarError.wrongPassword {
                item.phase = .locked(wrongPassword: true)
            } catch {
                item.phase = .failed(error.localizedDescription)
            }
        }
    }

    private func finished(_ item: ArchiveItem, report: ExtractionReport, wholeArchive: Bool) {
        let defaults = Prefs.defaults
        if defaults.bool(forKey: Prefs.playSound) {
            NSSound(named: "Glass")?.play()
        }
        if defaults.bool(forKey: Prefs.revealInFinder) {
            NSWorkspace.shared.activateFileViewerSelecting([report.outputURL])
        }
        if wholeArchive && defaults.bool(forKey: Prefs.trashArchive)
            && FolderAccess.shared.canWrite(item.url.deletingLastPathComponent()) {
            let volumes = Set((item.info?.volumes ?? []) + report.volumes + [item.url])
            for volume in volumes { try? FileManager.default.trashItem(at: volume, resultingItemURL: nil) }
        }
        if !NSApp.isActive { NSApp.requestUserAttention(.informationalRequest) }

        if item.openedFromFinder && defaults.bool(forKey: Prefs.quitWhenDone)
            && !items.contains(where: { $0.isBusy || $0.phase == .ready && $0.openedFromFinder }) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { NSApp.terminate(nil) }
        }
    }

    // MARK: - List management

    func remove(_ item: ArchiveItem) {
        item.cancelFlag.cancel()
        items.removeAll { $0.id == item.id }
        if selection == item.id { selection = items.last?.id }
    }

    func clearFinished() {
        items.removeAll { $0.phase == .done || $0.phase == .verified }
        if selectedItem == nil { selection = items.last?.id }
    }

    func revealInFinder(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func updateDockBadge() {
        let active = items.filter { $0.phase == .extracting }
        if let item = active.first, let progress = item.progress {
            NSApp.dockTile.badgeLabel = "\(Int(progress.fraction * 100))%"
        } else {
            NSApp.dockTile.badgeLabel = activeCount > 0 ? "…" : nil
        }
    }
}
