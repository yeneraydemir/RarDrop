import AppKit
import SwiftUI

@main
struct UnpacklyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = AppModel.shared

    init() {
        Prefs.registerDefaults()
    }

    var body: some Scene {
        Window("Unpackly", id: "main") {
            ContentView()
                .environment(model)
                .frame(minWidth: 780, minHeight: 500)
        }
        .defaultSize(width: 1040, height: 660)
        .windowToolbarStyle(.unified)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Open…") { model.presentOpenPanel() }
                    .keyboardShortcut("o")
            }
            CommandMenu("Archive") {
                Button("Extract") {
                    if let item = model.selectedItem { model.extract(item) }
                }
                .keyboardShortcut("e")
                .disabled(!(model.selectedItem?.canExtract ?? false))

                Button("Extract All") { model.extractAll() }
                    .keyboardShortcut("e", modifiers: [.command, .shift])
                    .disabled(!model.hasExtractableItems)

                Button("Verify Integrity") {
                    if let item = model.selectedItem { model.verify(item) }
                }
                .keyboardShortcut("t")
                .disabled(!(model.selectedItem?.canExtract ?? false))

                Divider()

                Button("Show in Finder") {
                    if let item = model.selectedItem { model.revealInFinder(item.url) }
                }
                .keyboardShortcut("r")
                .disabled(model.selectedItem == nil)

                Button("Remove from List") {
                    if let item = model.selectedItem { model.remove(item) }
                }
                .keyboardShortcut(.delete)
                .disabled(model.selectedItem == nil)
            }
        }

        Settings {
            SettingsView()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var launchedWithFiles = false

    func application(_ application: NSApplication, open urls: [URL]) {
        launchedWithFiles = true
        MainActor.assumeIsolated {
            AppModel.shared.open(urls, fromFinder: true)
        }
    }

    func applicationWillFinishLaunching(_ notification: Notification) {
        // Must run before Finder hands over files in application(_:open:).
        MainActor.assumeIsolated { FolderAccess.shared.restore() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DEBUG
        // Developer aid: UNPACKLY_SNAPSHOT=/path/shot.png renders the window to a PNG after a delay.
        if let path = ProcessInfo.processInfo.environment["UNPACKLY_SNAPSHOT"] {
            let delay = Double(ProcessInfo.processInfo.environment["UNPACKLY_SNAPSHOT_DELAY"] ?? "") ?? 2.5
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                guard let window = NSApp.windows.first(where: { $0.isVisible && $0.contentView != nil }),
                      let view = window.contentView?.superview ?? window.contentView,
                      let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
                view.cacheDisplay(in: view.bounds, to: rep)
                try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
                if ProcessInfo.processInfo.environment["UNPACKLY_SNAPSHOT_QUIT"] != nil { exit(0) }
            }
        }
        #endif
        // Let the main window appear first; never interrupt someone who just opened an archive.
        DispatchQueue.main.async {
            guard !self.launchedWithFiles else { return }
            MainActor.assumeIsolated { InstallAdvisor.adviseIfNeeded() }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let busy = MainActor.assumeIsolated { AppModel.shared.items.contains { $0.phase == .extracting || $0.phase == .queued } }
        guard busy else { return .terminateNow }
        let alert = NSAlert()
        alert.messageText = String(localized: "Extraction in progress")
        alert.informativeText = String(localized: "Quitting now will cancel the running extraction.")
        alert.addButton(withTitle: String(localized: "Keep Extracting"))
        alert.addButton(withTitle: String(localized: "Quit"))
        if alert.runModal() == .alertSecondButtonReturn {
            MainActor.assumeIsolated { AppModel.shared.items.forEach { $0.cancelFlag.cancel() } }
            return .terminateNow
        }
        return .terminateCancel
    }
}
