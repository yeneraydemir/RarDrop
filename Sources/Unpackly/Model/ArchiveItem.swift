import Foundation
import Observation
import os
import RarKit

/// Thread-safe cancellation flag shared with the extraction worker.
final class CancelFlag: Sendable {
    private let state = OSAllocatedUnfairLock(initialState: false)
    var isCancelled: Bool { state.withLock { $0 } }
    func cancel() { state.withLock { $0 = true } }
    func reset() { state.withLock { $0 = false } }
}

/// One archive in the sidebar and everything the UI shows about it.
@MainActor
@Observable
final class ArchiveItem: Identifiable {
    enum Phase: Equatable {
        case loading
        case locked(wrongPassword: Bool)
        case ready
        case queued
        case extracting
        case testing
        case done
        case verified
        case failed(String)
    }

    let id = UUID()
    let url: URL
    var phase: Phase = .loading
    var info: RarArchiveInfo?
    var tree: [FileNode] = []
    var password: String?
    var progress: ExtractionProgress?
    var startedAt: Date?
    var finishedAt: Date?
    var report: ExtractionReport?
    var customDestination: URL?
    /// Extract as soon as the contents are known (used for files opened from Finder).
    var extractWhenReady = false
    var openedFromFinder = false
    let cancelFlag = CancelFlag()

    init(url: URL) {
        self.url = url
    }

    var fileName: String { url.lastPathComponent }
    var displayName: String { RarVolumes.baseName(of: url) }

    var isBusy: Bool {
        switch phase {
        case .loading, .queued, .extracting, .testing: return true
        default: return false
        }
    }

    var canExtract: Bool {
        switch phase {
        case .ready, .done, .verified, .failed: return info != nil
        default: return false
        }
    }

    /// Bytes per second since the extraction started.
    var speed: Double? {
        guard let progress, let startedAt, progress.completedBytes > 0 else { return nil }
        let elapsed = Date().timeIntervalSince(startedAt)
        guard elapsed > 0.25 else { return nil }
        return Double(progress.completedBytes) / elapsed
    }

    var remainingTime: TimeInterval? {
        guard let progress, let speed, speed > 0 else { return nil }
        let remaining = Double(progress.totalBytes) - Double(progress.completedBytes)
        return max(0, remaining / speed)
    }
}
