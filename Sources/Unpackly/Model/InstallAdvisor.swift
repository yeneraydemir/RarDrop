import AppKit

/// Notices when the app runs from Downloads, a disk image or a translocated path, and helps the user
/// put it in Applications. The App Sandbox doesn't let the app move itself, so Finder does the move.
@MainActor
enum InstallAdvisor {
    static func isInstalled(_ bundle: URL) -> Bool {
        bundle.deletingLastPathComponent().pathComponents.contains("Applications")
    }

    static func adviseIfNeeded() {
        let bundle = Bundle.main.bundleURL
        guard bundle.pathExtension == "app",  // not `swift run`
              !isInstalled(bundle),
              !UserDefaults.standard.bool(forKey: Prefs.skipInstallAdvice) else { return }

        let alert = NSAlert()
        alert.messageText = String(localized: "Move Unpackly to the Applications folder?")
        alert.informativeText = String(localized: "Unpackly is not installed yet. Drag it into the Applications folder to see it in Launchpad and Spotlight and to open .rar files with it.")
        alert.addButton(withTitle: String(localized: "Quit and Open Applications"))
        alert.addButton(withTitle: String(localized: "Not Now"))
        alert.showsSuppressionButton = true

        let response = alert.runModal()
        if alert.suppressionButton?.state == .on {
            UserDefaults.standard.set(true, forKey: Prefs.skipInstallAdvice)
        }
        guard response == .alertFirstButtonReturn else { return }

        // A translocated app runs from a hidden read-only copy; showing that would only confuse.
        if !bundle.path.contains("/AppTranslocation/") {
            NSWorkspace.shared.activateFileViewerSelecting([bundle])
        }
        NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications", isDirectory: true))
        NSApp.terminate(nil)
    }
}
