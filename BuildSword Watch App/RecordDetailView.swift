import SwiftUI

struct RecordDetailView: View {
    let record: ForgeRecord
    let onDelete: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var showDeleteConfirm = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                swordPreview

                detailRow("锻造时间", dateLabel(record.date))
                detailRow("得分", String(format: "%.1f", record.score))
                detailRow("总次数", "\(record.strokes)")
                detailRow("时长", timeLabel(record.duration))
                detailRow("频率", "\(record.avgRPM) rpm")

                Button("丢弃这把剑", role: .destructive) {
                    showDeleteConfirm = true
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
                .padding(.top, 2)
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle(record.rankName)
        .navigationBarTitleDisplayMode(.inline)
        .alert("丢弃这把剑？", isPresented: $showDeleteConfirm) {
            Button("取消", role: .cancel) {}
            Button("确认丢弃", role: .destructive) {
                onDelete()
                dismiss()
            }
        } message: {
            Text("删除后不可恢复")
        }
    }

    private var swordPreview: some View {
        Group {
            if let image = SwordSpriteSheet.shared.image(for: SwordCatalog.spriteID(forRankName: record.rankName)) {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.none)
                    .scaledToFit()
                    .frame(height: 44)
            } else {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.white.opacity(0.08))
                    .frame(height: 44)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
    }

    private func detailRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.caption2)
                .bold()
        }
    }

    private func dateLabel(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.string(from: date)
    }

    private func timeLabel(_ duration: TimeInterval) -> String {
        let s = Int(duration.rounded())
        return "\(s / 60)m\(String(format: "%02d", s % 60))s"
    }
}
