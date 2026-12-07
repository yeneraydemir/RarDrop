import AppKit
import RarKit
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    var body: some View {
        TabView {
            GeneralSettings()
                .tabItem { Label("General", systemImage: "gearshape") }
            AboutView()
                .tabItem { Label("About", systemImage: "info.circle") }
        }
        .frame(width: 540)
    }
}

private struct GeneralSettings: View {
    @AppStorage(Prefs.finderAction) private var finderAction = FinderAction.extract.rawValue
    @AppStorage(Prefs.destinationMode) private var destinationMode = DestinationMode.nextToArchive.rawValue
    @AppStorage(Prefs.customDestination) private var customDestination = NSHomeDirectory()
    @AppStorage(Prefs.subfolderPolicy) private var subfolderPolicy = SubfolderPolicy.smart.rawValue
    @AppStorage(Prefs.revealInFinder) private var revealInFinder = true
    @AppStorage(Prefs.trashArchive) private var trashArchive = false
    @AppStorage(Prefs.playSound) private var playSound = true
    @AppStorage(Prefs.quitWhenDone) private var quitWhenDone = false

    @State private var defaultAppMessage: LocalizedStringKey?

    var body: some View {
        Form {
            Section {
                Picker("When opening from Finder", selection: $finderAction) {
                    Text("Extract immediately").tag(FinderAction.extract.rawValue)
                    Text("Show contents first").tag(FinderAction.show.rawValue)
                }
                Toggle("Quit after extracting files opened from Finder", isOn: $quitWhenDone)
            }

            Section("Destination") {
                Picker("Extract to", selection: $destinationMode) {
                    Text("Same folder as the archive").tag(DestinationMode.nextToArchive.rawValue)
                    Text("Ask every time").tag(DestinationMode.ask.rawValue)
                    Text("A fixed folder").tag(DestinationMode.custom.rawValue)
                }
                if destinationMode == DestinationMode.custom.rawValue {
                    LabeledContent("Folder") {
                        HStack {
                            Text(customDestination.replacingOccurrences(of: NSHomeDirectory(), with: "~"))
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Button("Choose…", action: chooseFolder)
                        }
                    }
                }
                Picker("Create a folder", selection: $subfolderPolicy) {
                    Text("Only when needed").tag(SubfolderPolicy.smart.rawValue)
                    Text("Always").tag(SubfolderPolicy.always.rawValue)
                    Text("Never").tag(SubfolderPolicy.never.rawValue)
                }
                Text("“Only when needed” puts a single file or folder directly in place and wraps several items in a folder named after the archive. Existing files are never overwritten.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("After extraction") {
                Toggle("Show the files in Finder", isOn: $revealInFinder)
                Toggle("Play a sound", isOn: $playSound)
                Toggle("Move the archive to the Trash", isOn: $trashArchive)
            }

            Section {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Folder access")
                        Text("Unpackly runs in the macOS App Sandbox and only touches folders you allow. Downloads is always allowed.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Reset") { FolderAccess.shared.forgetAll() }
                }
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Default app for RAR files")
                        if let defaultAppMessage {
                            Text(defaultAppMessage).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Button("Make Default", action: makeDefault)
                }
            }
        }
        .formStyle(.grouped)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.directoryURL = URL(fileURLWithPath: customDestination)
        if panel.runModal() == .OK, let url = panel.url {
            customDestination = url.path
            FolderAccess.shared.remember(url)
        }
    }

    private func makeDefault() {
        let types = ["com.rarlab.rar-archive", "public.rar-archive"].compactMap { UTType($0) }
            + [UTType(filenameExtension: "rar")].compactMap { $0 }
        let appURL = Bundle.main.bundleURL
        Task {
            var ok = false
            for type in Set(types) {
                do {
                    try await NSWorkspace.shared.setDefaultApplication(at: appURL, toOpen: type)
                    ok = true
                } catch {
                    continue
                }
            }
            defaultAppMessage = ok ? "Unpackly now opens .rar files." : "macOS didn't allow the change."
        }
    }
}

private struct AboutView: View {
    private var version: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(v) (\(b))"
    }

    var body: some View {
        VStack(spacing: 12) {
            if let icon = NSApp.applicationIconImage {
                Image(nsImage: icon).resizable().frame(width: 96, height: 96)
            }
            Text("Unpackly").font(.title.weight(.bold))
            Text("Version \(version)").foregroundStyle(.secondary)
            Text("A fast, native RAR extractor for macOS.")
            Divider().padding(.horizontal, 60)
            Text("Uses the UnRAR library by Alexander Roshal (API v\(RarArchive.unrarAPIVersion)). UnRAR source code may not be used to develop a RAR (WinRAR) compatible archiver.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 30)
            Link("github.com/yeneraydemir/RarDrop", destination: URL(string: "https://github.com/yeneraydemir/RarDrop")!)
                .font(.callout)
        }
        .padding(28)
        .frame(maxWidth: .infinity)
    }
}
