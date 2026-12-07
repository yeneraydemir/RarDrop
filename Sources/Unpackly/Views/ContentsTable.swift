import RarKit
import SwiftUI

/// Tree of the archive contents with Finder-style icons, sizes and dates.
struct ContentsTable: View {
    let item: ArchiveItem
    let search: String
    @Binding var selection: Set<FileNode.ID>

    @State private var sortOrder = [KeyPathComparator(\FileNode.name, comparator: .localizedStandard)]

    private var rows: [FileNode] {
        let query = search.trimmingCharacters(in: .whitespaces)
        let base = query.isEmpty ? item.tree : FileNode.search(query, in: item.info?.entries ?? [])
        return sorted(base)
    }

    var body: some View {
        let rows = rows
        Group {
            if rows.isEmpty {
                ContentUnavailableView.search(text: search)
            } else {
                Table(rows, children: \.children, selection: $selection, sortOrder: $sortOrder) {
                    TableColumn("Name", value: \.name, comparator: .localizedStandard) { node in
                        HStack(spacing: 7) {
                            Image(nsImage: FileIcons.icon(for: node.name, isDirectory: node.isDirectory))
                                .resizable()
                                .frame(width: 18, height: 18)
                            Text(node.name)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            if node.isEncrypted {
                                Image(systemName: "lock.fill")
                                    .font(.caption2)
                                    .foregroundStyle(.orange)
                            }
                            if !search.isEmpty, !node.parentPath.isEmpty {
                                Text(node.parentPath)
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                                    .lineLimit(1)
                                    .truncationMode(.head)
                            }
                        }
                        .help(node.id)
                    }
                    .width(min: 220, ideal: 380)

                    TableColumn("Size", value: \.size) { node in
                        Text(Format.bytes(node.size))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .width(min: 70, ideal: 90)

                    TableColumn("Packed", value: \.packedSize) { node in
                        Text(node.isDirectory && node.packedSize == 0 ? "–" : Format.bytes(node.packedSize))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .width(min: 70, ideal: 90)

                    TableColumn("Modified", value: \.sortDate) { node in
                        Text(node.modified.map { Format.date.string(from: $0) } ?? "–")
                            .foregroundStyle(.secondary)
                    }
                    .width(min: 110, ideal: 160)
                }
                .tableStyle(.inset(alternatesRowBackgrounds: true))
            }
        }
    }

    private func sorted(_ nodes: [FileNode]) -> [FileNode] {
        nodes
            .sorted { a, b in
                if a.isDirectory != b.isDirectory { return a.isDirectory }
                return sortOrder.compare(a, b) == .orderedAscending
            }
            .map { node in
                var copy = node
                if let children = node.children { copy.children = sorted(children) }
                return copy
            }
    }
}

extension FileNode {
    var sortDate: Date { modified ?? .distantPast }
}

private extension Array where Element == KeyPathComparator<FileNode> {
    func compare(_ a: FileNode, _ b: FileNode) -> ComparisonResult {
        for comparator in self {
            let result = comparator.compare(a, b)
            if result != .orderedSame { return result }
        }
        return .orderedSame
    }
}
