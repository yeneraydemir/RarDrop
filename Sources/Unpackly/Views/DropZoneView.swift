import SwiftUI

/// Empty state: a large, friendly drop target.
struct DropZoneView: View {
    @Environment(AppModel.self) private var model
    @State private var hovering = false

    var body: some View {
        let targeted = model.isDropTargeted
        VStack(spacing: 0) {
            Spacer(minLength: 24)

            VStack(spacing: 22) {
                ZStack {
                    Circle()
                        .fill(Brand.accent.opacity(targeted ? 0.22 : 0.10))
                        .frame(width: 168, height: 168)
                        .blur(radius: 18)
                    ArchiveGlyph(size: 104, symbol: targeted ? "arrow.down.doc.fill" : "archivebox.fill")
                        .scaleEffect(targeted ? 1.08 : 1)
                        .rotationEffect(.degrees(targeted ? -4 : 0))
                }

                VStack(spacing: 8) {
                    Text(targeted ? "Release to open" : "Drop RAR archives here")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                    Text("RAR 1.5 – 7 · RAR5 · password protected · multi-volume")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                Button {
                    model.presentOpenPanel()
                } label: {
                    Label("Choose Archives…", systemImage: "folder")
                        .padding(.horizontal, 10)
                        .padding(.vertical, 3)
                }
                .buttonStyle(.borderedProminent)
                .tint(Brand.accent)
                .controlSize(.large)
                .keyboardShortcut("o")
            }
            .padding(48)
            .frame(maxWidth: 620)
            .background {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(targeted ? Brand.accent.opacity(0.07) : Color.primary.opacity(0.025))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .strokeBorder(
                        targeted ? AnyShapeStyle(Brand.gradient) : AnyShapeStyle(Color.secondary.opacity(0.35)),
                        style: StrokeStyle(lineWidth: targeted ? 3 : 1.5, dash: [9, 7]))
            }
            .padding(.horizontal, 40)

            Spacer(minLength: 24)

            HStack(spacing: 22) {
                Hint(symbol: "hand.point.up.left", text: "Double-click a .rar file in Finder")
                Hint(symbol: "dock.rectangle", text: "Drop archives on the Dock icon")
                Hint(symbol: "gearshape", text: "Customize in Settings (⌘,)")
            }
            .padding(.bottom, 22)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: targeted)
    }
}

private struct Hint: View {
    let symbol: String
    let text: LocalizedStringKey

    var body: some View {
        Label(text, systemImage: symbol)
            .font(.caption)
            .foregroundStyle(.secondary)
    }
}
