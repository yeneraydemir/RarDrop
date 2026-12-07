import RarKit
import SwiftUI

struct ArchiveDetailView: View {
    @Environment(AppModel.self) private var model
    let item: ArchiveItem

    @State private var search = ""
    @State private var selection = Set<FileNode.ID>()

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                HeaderCard(item: item)
                statusCard
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)

            if item.info != nil {
                Divider()
                ContentsTable(item: item, search: search, selection: $selection)
            } else {
                Spacer()
            }

            Divider()
            ActionBar(item: item, selection: selection)
        }
        .searchable(text: $search, placement: .toolbar, prompt: "Search in archive")
        .navigationTitle(item.displayName)
        .navigationSubtitle(item.info.map { Format.bytes($0.archiveFileSize) } ?? "")
    }

    @ViewBuilder private var statusCard: some View {
        switch item.phase {
        case .loading:
            HStack(spacing: 10) {
                ProgressView().controlSize(.small)
                Text("Reading archive…").foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
        case .locked(let wrong):
            PasswordCard(item: item, wrongPassword: wrong)
        case .failed(let message):
            MessageCard(symbol: "exclamationmark.triangle.fill", color: .red,
                        title: "Something went wrong", message: message) {
                Button("Try Again") {
                    if item.info == nil { model.load(item) } else { model.extract(item) }
                }
            }
        case .done:
            if let report = item.report {
                DoneCard(item: item, report: report)
            }
        case .verified:
            MessageCard(symbol: "checkmark.shield.fill", color: .green,
                        title: "Archive is OK",
                        message: String(localized: "Every file passed its checksum test.")) { EmptyView() }
        default:
            EmptyView()
        }
    }
}

// MARK: - Header

private struct HeaderCard: View {
    @Environment(AppModel.self) private var model
    let item: ArchiveItem

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                ArchiveGlyph(size: 54)
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.displayName)
                        .font(.title2.weight(.semibold))
                        .lineLimit(2)
                        .textSelection(.enabled)
                    Button {
                        model.revealInFinder(item.url)
                    } label: {
                        Text(item.url.deletingLastPathComponent().path(percentEncoded: false)
                             .replacingOccurrences(of: NSHomeDirectory(), with: "~"))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .buttonStyle(.plain)
                    .help("Show in Finder")

                    if let info = item.info {
                        badges(info)
                            .padding(.top, 4)
                    }
                }
                Spacer(minLength: 0)
            }

            if let info = item.info {
                Divider()
                HStack(spacing: 12) {
                    StatTile(value: info.fileCount.formatted(), caption: "Files", symbol: "doc.on.doc")
                    StatTile(value: Format.bytes(info.totalSize), caption: "Unpacked size",
                             symbol: "arrow.up.left.and.arrow.down.right")
                    StatTile(value: Format.bytes(info.archiveFileSize), caption: "Archive size",
                             symbol: "archivebox")
                    StatTile(value: ratio(info), caption: "Compression", symbol: "gauge.with.dots.needle.50percent")
                }
                DestinationRow(item: item)
            }
        }
        .card()
    }

    private func ratio(_ info: RarArchiveInfo) -> String {
        guard info.totalSize > 0 else { return "–" }
        let saved = 1 - Double(info.archiveFileSize) / Double(info.totalSize)
        return Format.percent(max(0, saved))
    }

    @ViewBuilder private func badges(_ info: RarArchiveInfo) -> some View {
        HStack(spacing: 6) {
            if info.isEncrypted {
                Badge(title: info.hasEncryptedHeaders ? "Encrypted names" : "Encrypted",
                      symbol: "lock.fill", color: .orange)
            }
            if info.isMultiVolume {
                Badge(title: "\(info.volumes.count) parts", symbol: "square.stack.3d.up.fill", color: .blue)
            }
            if info.isSolid {
                Badge(title: "Solid", symbol: "cube.fill", color: .purple)
            }
            if info.hasRecoveryRecord {
                Badge(title: "Recovery record", symbol: "cross.case.fill", color: .green)
            }
            if info.isLocked {
                Badge(title: "Locked", symbol: "lock.doc.fill", color: .secondary)
            }
        }
    }
}

private struct DestinationRow: View {
    @Environment(AppModel.self) private var model
    @AppStorage(Prefs.destinationMode) private var destinationMode = DestinationMode.nextToArchive.rawValue
    @AppStorage(Prefs.subfolderPolicy) private var subfolderPolicy = SubfolderPolicy.smart.rawValue
    let item: ArchiveItem

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "folder.fill")
                .foregroundStyle(.blue)
            Text("Extract to")
                .foregroundStyle(.secondary)
            if let destination = model.plannedDestination(for: item) {
                Text(destination.path(percentEncoded: false).replacingOccurrences(of: NSHomeDirectory(), with: "~"))
                    .fontWeight(.medium)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(destination.path(percentEncoded: false))
            } else {
                Text("Ask when extracting").fontWeight(.medium)
            }
            Spacer()
            if item.customDestination != nil {
                Button("Reset") { item.customDestination = nil }
                    .buttonStyle(.link)
            }
            Button("Change…") { model.chooseDestination(for: item) }
                .controlSize(.small)
        }
        .font(.callout)
        .id(destinationMode + subfolderPolicy)
    }
}

// MARK: - Status cards

private struct PasswordCard: View {
    @Environment(AppModel.self) private var model
    let item: ArchiveItem
    let wrongPassword: Bool

    @State private var password = ""
    @State private var reveal = false
    @FocusState private var focused: Bool
    @State private var shake = 0.0

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "lock.fill")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(Color.orange.gradient, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("This archive is password protected").font(.headline)
                    Text(wrongPassword ? "That password didn't work. Please try again."
                                       : "Enter the password to unlock it.")
                        .font(.callout)
                        .foregroundStyle(wrongPassword ? .red : .secondary)
                }
                HStack(spacing: 8) {
                    Group {
                        if reveal {
                            TextField("Password", text: $password)
                        } else {
                            SecureField("Password", text: $password)
                        }
                    }
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 320)
                    .focused($focused)
                    .onSubmit(submit)
                    .modifier(Shake(amount: shake))

                    Button {
                        reveal.toggle()
                    } label: {
                        Image(systemName: reveal ? "eye.slash" : "eye")
                    }
                    .buttonStyle(.borderless)
                    .help(reveal ? "Hide password" : "Show password")

                    Button("Unlock", action: submit)
                        .buttonStyle(.borderedProminent)
                        .tint(Brand.accent)
                        .disabled(password.isEmpty)
                        .keyboardShortcut(.defaultAction)
                }
            }
            Spacer(minLength: 0)
        }
        .card()
        .onAppear {
            focused = true
            if wrongPassword { withAnimation(.default) { shake += 1 } }
        }
    }

    private func submit() {
        guard !password.isEmpty else { return }
        model.unlock(item, password: password)
    }
}

private struct Shake: GeometryEffect {
    var amount: Double
    var animatableData: Double {
        get { amount }
        set { amount = newValue }
    }
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 8 * sin(amount * .pi * 4), y: 0))
    }
}

private struct DoneCard: View {
    @Environment(AppModel.self) private var model
    let item: ArchiveItem
    let report: ExtractionReport

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "checkmark")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(Color.green.gradient, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text("Extraction complete").font(.headline)
                Text(summary)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer()
            Button("Open") { NSWorkspace.shared.open(report.outputURL) }
            Button("Show in Finder") { model.revealInFinder(report.outputURL) }
                .buttonStyle(.borderedProminent)
                .tint(.green)
        }
        .card()
    }

    private var summary: String {
        var text = String(localized: "\(report.extractedFiles) files · \(Format.bytes(report.extractedBytes)) → \(report.outputURL.lastPathComponent)")
        if let start = item.startedAt, let end = item.finishedAt {
            text += " · " + Format.duration(end.timeIntervalSince(start))
        }
        return text
    }
}

private struct MessageCard<Actions: View>: View {
    let symbol: String
    let color: Color
    let title: LocalizedStringKey
    let message: String
    @ViewBuilder let actions: () -> Actions

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(color.gradient, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(message).font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
            }
            Spacer()
            actions()
        }
        .card()
    }
}

// MARK: - Bottom bar

private struct ActionBar: View {
    @Environment(AppModel.self) private var model
    let item: ArchiveItem
    let selection: Set<FileNode.ID>

    var body: some View {
        HStack(spacing: 12) {
            switch item.phase {
            case .extracting, .queued:
                ProgressSection(item: item)
                Button(role: .cancel) {
                    model.cancel(item)
                } label: {
                    Text("Cancel")
                }
                .keyboardShortcut(.cancelAction)
            case .testing:
                ProgressView().controlSize(.small)
                Text("Verifying checksums…").foregroundStyle(.secondary)
                Spacer()
            case .locked, .loading:
                Spacer()
            default:
                summary
                Spacer()
                Button {
                    model.verify(item)
                } label: {
                    Label("Verify", systemImage: "checkmark.shield")
                }
                .disabled(!item.canExtract)
                .help("Test every file's checksum without extracting (⌘T)")

                if !selection.isEmpty {
                    Button {
                        model.extract(item, selection: selection)
                    } label: {
                        Label("Extract Selected (\(selection.count))", systemImage: "square.and.arrow.down")
                    }
                    .disabled(!item.canExtract)
                }

                Button {
                    model.extract(item)
                } label: {
                    Label(item.phase == .done ? "Extract Again" : "Extract", systemImage: "arrow.down.circle.fill")
                        .padding(.horizontal, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(Brand.accent)
                .controlSize(.large)
                .disabled(!item.canExtract)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(.bar)
    }

    @ViewBuilder private var summary: some View {
        if let info = item.info {
            Text(selection.isEmpty
                 ? String(localized: "\(info.fileCount) files, \(Format.bytes(info.totalSize))")
                 : String(localized: "\(selection.count) selected"))
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }
}

private struct ProgressSection: View {
    let item: ArchiveItem

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { _ in
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    if item.phase == .queued {
                        Text("Waiting for other archives…").font(.callout.weight(.medium))
                    } else {
                        Text(item.progress.map { Format.percent($0.fraction) } ?? "0 %")
                            .font(.system(.callout, design: .rounded).weight(.semibold))
                            .monospacedDigit()
                        if let p = item.progress {
                            Text("\(Format.bytes(p.completedBytes)) of \(Format.bytes(p.totalBytes))")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                    }
                    Spacer()
                    if let speed = item.speed {
                        Text(Format.speed(speed))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    if let remaining = item.remainingTime, remaining > 1 {
                        Text("· \(Format.duration(remaining)) left")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }
                ProgressView(value: item.progress?.fraction ?? 0)
                    .tint(Brand.accent)
                if let file = item.progress?.currentFile, !file.isEmpty {
                    Text(file)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }
}
