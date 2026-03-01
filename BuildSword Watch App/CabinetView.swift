import SwiftUI

struct CabinetView: View {
    let records: [ForgeRecord]
    let onDeleteRecord: (UUID) -> Void

    private let columns: [GridItem] = [
        GridItem(.flexible(), spacing: 6),
        GridItem(.flexible(), spacing: 6),
        GridItem(.flexible(), spacing: 6),
    ]

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 8) {
                Text("展示柜")
                    .font(.headline)

                LazyVGrid(columns: columns, spacing: 6) {
                    ForEach(Array(displaySlots.enumerated()), id: \.offset) { index, slot in
                        if let record = slot {
                            NavigationLink {
                                RecordDetailView(record: record) {
                                    onDeleteRecord(record.id)
                                }
                            } label: {
                                swordCell(record: record, rank: index + 1)
                            }
                            .buttonStyle(.plain)
                        } else {
                            placeholderCell(rank: index + 1)
                        }
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.top, 4)
            .navigationTitle("")
        }
    }

    private var sortedTopSix: [ForgeRecord] {
        Array(
            records
                .sorted {
                    if $0.score != $1.score { return $0.score > $1.score }
                    if $0.duration != $1.duration { return $0.duration > $1.duration }
                    return $0.date > $1.date
                }
                .prefix(6)
        )
    }

    private var displaySlots: [ForgeRecord?] {
        var slots = sortedTopSix.map { Optional($0) }
        if slots.count < 6 {
            slots.append(contentsOf: Array(repeating: nil, count: 6 - slots.count))
        }
        return slots
    }

    private func swordCell(record: ForgeRecord, rank: Int) -> some View {
        VStack(spacing: 2) {
            swordThumbnail(for: record)
                .frame(height: 30)

            Text("#\(rank)")
                .font(.caption2)
                .foregroundStyle(.secondary)

            Text(String(format: "%.1f", record.score))
                .font(.caption2)
                .bold()
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
    }

    private func placeholderCell(rank: Int) -> some View {
        VStack(spacing: 2) {
            Image(systemName: "square.dashed")
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(height: 30)

            Text("#\(rank)")
                .font(.caption2)
                .foregroundStyle(.secondary)

            Text("待锻造")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))
    }

    private func swordThumbnail(for record: ForgeRecord) -> some View {
        Group {
            if let image = SwordSpriteSheet.shared.image(for: SwordCatalog.spriteID(forRankName: record.rankName)) {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.none)
                    .scaledToFit()
            } else {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color.white.opacity(0.08))
            }
        }
    }
}
