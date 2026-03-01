import Foundation
import SwiftUI
import Combine

struct ForgeRecord: Identifiable, Codable {
    let id: UUID
    let date: Date
    let duration: TimeInterval
    let strokes: Int
    let avgRPM: Int
    let score: Double
    let rankName: String
}

final class ForgeRecordStore: ObservableObject {
    @Published private(set) var records: [ForgeRecord] = []
    @Published private(set) var targetDuration: TimeInterval = 360

    private let defaults: UserDefaults
    private let recordsKey = "forge.records.v1"
    private let minimumValidDuration: TimeInterval = 30

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        load()
        refreshTargetDuration()
    }

    func recordSession(duration: TimeInterval, strokes: Int, avgRPM: Int, result: ForgeResult?) {
        let record = ForgeRecord(
            id: UUID(),
            date: Date(),
            duration: duration,
            strokes: strokes,
            avgRPM: avgRPM,
            score: result?.score ?? 0,
            rankName: result?.rank.rawValue ?? "未锻成"
        )

        records.insert(record, at: 0)
        if records.count > 200 {
            records = Array(records.prefix(200))
        }

        save()
        refreshTargetDuration()
    }

    func deleteRecord(id: UUID) {
        records.removeAll { $0.id == id }
        save()
        refreshTargetDuration()
    }

    private func refreshTargetDuration() {
        let valid = records.filter { $0.duration >= minimumValidDuration }
        guard !valid.isEmpty else {
            targetDuration = 360
            return
        }

        let sum = valid.reduce(0.0) { $0 + $1.duration }
        targetDuration = sum / Double(valid.count)
    }

    private func load() {
        guard let data = defaults.data(forKey: recordsKey) else { return }
        guard let decoded = try? JSONDecoder().decode([ForgeRecord].self, from: data) else { return }
        records = decoded
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(records) else { return }
        defaults.set(data, forKey: recordsKey)
    }
}
