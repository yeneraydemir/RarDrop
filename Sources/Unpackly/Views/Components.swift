import AppKit
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Brand

enum Brand {
    static let gradient = LinearGradient(
        colors: [Color(red: 0.36, green: 0.36, blue: 0.98), Color(red: 0.62, green: 0.30, blue: 1.0)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    static let accent = Color(red: 0.47, green: 0.34, blue: 0.99)
}

// MARK: - Formatting

enum Format {
    static func bytes(_ value: UInt64) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(clamping: value), countStyle: .file)
    }

    static func speed(_ bytesPerSecond: Double) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(bytesPerSecond), countStyle: .file) + "/s"
    }

    static func duration(_ seconds: TimeInterval) -> String {
        let formatter = DateComponentsFormatter()
        formatter.unitsStyle = .abbreviated
        formatter.allowedUnits = seconds >= 3600 ? [.hour, .minute] : (seconds >= 60 ? [.minute, .second] : [.second])
        formatter.maximumUnitCount = 2
        return formatter.string(from: max(1, seconds.rounded())) ?? ""
    }

    static let date: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        f.doesRelativeDateFormatting = true
        return f
    }()

    static func percent(_ fraction: Double) -> String {
        fraction.formatted(.percent.precision(.fractionLength(0)))
    }
}

// MARK: - Icons

@MainActor
enum FileIcons {
    private static var cache: [String: NSImage] = [:]

    static func icon(for name: String, isDirectory: Bool) -> NSImage {
        let key = isDirectory ? "/folder" : (name as NSString).pathExtension.lowercased()
        if let cached = cache[key] { return cached }
        let type: UTType = isDirectory ? .folder : (UTType(filenameExtension: key) ?? .data)
        let image = NSWorkspace.shared.icon(for: type)
        cache[key] = image
        return image
    }
}

/// The app's archive glyph: a gradient tile with a box symbol.
struct ArchiveGlyph: View {
    var size: CGFloat = 32
    var symbol = "archivebox.fill"
    var tint: AnyShapeStyle = AnyShapeStyle(Brand.gradient)

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
            .fill(tint)
            .overlay(
                RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                    .strokeBorder(.white.opacity(0.18), lineWidth: 1)
            )
            .overlay(
                Image(systemName: symbol)
                    .font(.system(size: size * 0.48, weight: .semibold))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.15), radius: 1, y: 1)
            )
            .frame(width: size, height: size)
            .shadow(color: Brand.accent.opacity(0.25), radius: size * 0.12, y: size * 0.05)
    }
}

/// Small capsule label ("Encrypted", "Solid", …).
struct Badge: View {
    let title: LocalizedStringKey
    let symbol: String
    var color: Color = .secondary

    var body: some View {
        Label(title, systemImage: symbol)
            .font(.caption.weight(.medium))
            .labelStyle(.titleAndIcon)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .foregroundStyle(color)
            .background(color.opacity(0.12), in: Capsule())
    }
}

/// A big number with a caption.
struct StatTile: View {
    let value: String
    let caption: LocalizedStringKey
    let symbol: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Brand.accent)
                .frame(width: 30, height: 30)
                .background(Brand.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(value)
                    .font(.system(.body, design: .rounded).weight(.semibold))
                    .monospacedDigit()
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Rounded card background used across the detail view.
struct CardBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .background(.background.secondary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(.separator.opacity(0.6), lineWidth: 0.5)
            )
    }
}

extension View {
    func card() -> some View { modifier(CardBackground()) }
}
