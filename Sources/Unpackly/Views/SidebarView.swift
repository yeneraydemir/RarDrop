import RarKit
import SwiftUI

struct SidebarView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        List(selection: $model.selection) {
            Section("Archives") {
                ForEach(model.items) { item in
                    SidebarRow(item: item)
                        .tag(item.id)
                        .contextMenu {
                            Button("Extract") { model.extract(item) }
                                .disabled(!item.canExtract)
                            Button("Verify Integrity") { model.verify(item) }
                                .disabled(!item.canExtract)
                            Divider()
                            Button("Show in Finder") { model.revealInFinder(item.url) }
                            if let output = item.report?.outputURL {
                                Button("Show Extracted Files") { model.revealInFinder(output) }
                            }
                            Divider()
                            Button("Remove from List", role: .destructive) { model.remove(item) }
                        }
                }
            }
        }
        .listStyle(.sidebar)
    }
}

struct SidebarRow: View {
    let item: ArchiveItem

    var body: some View {
        HStack(spacing: 10) {
            ArchiveGlyph(size: 30, symbol: symbol, tint: tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.displayName)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                    .truncationMode(.middle)
                subtitle
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            trailing
        }
        .padding(.vertical, 3)
    }

    private var symbol: String {
        switch item.phase {
        case .locked: return "lock.fill"
        case .failed: return "exclamationmark.triangle.fill"
        case .done: return "checkmark"
        case .verified: return "checkmark.shield.fill"
        default: return "archivebox.fill"
        }
    }

    private var tint: AnyShapeStyle {
        switch item.phase {
        case .failed: return AnyShapeStyle(Color.red.gradient)
        case .locked: return AnyShapeStyle(Color.orange.gradient)
        case .done, .verified: return AnyShapeStyle(Color.green.gradient)
        default: return AnyShapeStyle(Brand.gradient)
        }
    }

    @ViewBuilder private var subtitle: some View {
        switch item.phase {
        case .loading: Text("Reading…")
        case .locked: Text("Password required")
        case .queued: Text("Waiting…")
        case .testing: Text("Verifying…")
        case .extracting:
            if let p = item.progress {
                Text("\(Format.percent(p.fraction)) · \(Format.bytes(p.completedBytes))")
            } else {
                Text("Extracting…")
            }
        case .done: Text("Extracted")
        case .verified: Text("Archive is OK")
        case .failed(let message): Text(message)
        case .ready:
            if let info = item.info {
                Text("\(info.fileCount) files · \(Format.bytes(info.totalSize))")
            } else {
                Text(item.fileName)
            }
        }
    }

    @ViewBuilder private var trailing: some View {
        switch item.phase {
        case .loading, .queued, .testing:
            ProgressView().controlSize(.small)
        case .extracting:
            ProgressView(value: item.progress?.fraction ?? 0)
                .progressViewStyle(.circular)
                .controlSize(.small)
        default:
            EmptyView()
        }
    }
}
