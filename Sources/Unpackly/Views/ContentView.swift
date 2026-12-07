import RarKit
import SwiftUI

struct ContentView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        Group {
            if model.items.isEmpty {
                DropZoneView()
                    .toolbar { toolbarContent }
            } else {
                NavigationSplitView {
                    SidebarView()
                        .navigationSplitViewColumnWidth(min: 220, ideal: 260, max: 360)
                } detail: {
                    if let item = model.selectedItem {
                        ArchiveDetailView(item: item)
                            .id(item.id)
                    } else {
                        ContentUnavailableView("No Archive Selected", systemImage: "archivebox",
                                               description: Text("Select an archive in the sidebar."))
                    }
                }
                .toolbar { toolbarContent }
            }
        }
        .navigationTitle("Unpackly")
        .dropDestination(for: URL.self) { urls, _ in
            model.open(urls)
            return !urls.isEmpty
        } isTargeted: { model.isDropTargeted = $0 }
        .overlay {
            if model.isDropTargeted && !model.items.isEmpty {
                DropHighlight()
            }
        }
        .animation(.smooth(duration: 0.25), value: model.items.isEmpty)
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            Button {
                model.presentOpenPanel()
            } label: {
                Label("Open", systemImage: "plus")
            }
            .help("Open archives (⌘O)")

            if model.items.count > 1 {
                Button {
                    model.extractAll()
                } label: {
                    Label("Extract All", systemImage: "square.and.arrow.down.on.square")
                }
                .disabled(!model.hasExtractableItems)
                .help("Extract every ready archive (⇧⌘E)")
            }

            if model.hasFinishedItems {
                Button {
                    model.clearFinished()
                } label: {
                    Label("Clear Finished", systemImage: "checkmark.circle.badge.xmark")
                }
                .help("Remove finished archives from the list")
            }
        }
    }
}

/// Full-window highlight shown while files are dragged over a non-empty window.
struct DropHighlight: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Brand.accent.opacity(0.08))
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Brand.gradient, style: StrokeStyle(lineWidth: 3, dash: [10, 6]))
            VStack(spacing: 10) {
                ArchiveGlyph(size: 64, symbol: "arrow.down.doc.fill")
                Text("Drop to add archives")
                    .font(.title3.weight(.semibold))
            }
            .padding(24)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .padding(10)
        .allowsHitTesting(false)
        .transition(.opacity)
    }
}
