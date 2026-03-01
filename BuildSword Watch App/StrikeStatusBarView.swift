import SwiftUI

struct StrikeStatusBarView: View {
    let rpm: Int
    let isForging: Bool

    private var fillRatio: Double {
        guard isForging else { return 0 }
        return max(0, min(1, Double(rpm) / 120.0))
    }

    private func fillColor(at time: TimeInterval) -> Color {
        if rpm < 30 {
            return .red
        }
        if rpm <= 70 {
            return .green
        }
        if rpm <= 110 {
            return .yellow
        }
        let hue = (time * 0.22).truncatingRemainder(dividingBy: 1)
        return Color(hue: hue, saturation: 0.85, brightness: 0.95)
    }

    var body: some View {
        GeometryReader { geo in
            let size = geo.size

            TimelineView(.animation(minimumInterval: 1.0 / 24.0)) { timeline in
                let time = timeline.date.timeIntervalSinceReferenceDate
                let color = fillColor(at: time)
                let usableWidth = max(1, size.width - 4)
                let fillWidth = usableWidth * fillRatio

                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 7)
                        .fill(Color.white.opacity(0.05))

                    if fillWidth > 0 {
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 6)
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            color.opacity(0.72),
                                            color.opacity(0.95)
                                        ],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )

                            Capsule()
                                .fill(Color.white.opacity(0.25))
                                .frame(width: max(6, min(16, fillWidth * 0.08)), height: size.height * 0.56)
                                .offset(x: max(0, fillWidth - max(6, min(16, fillWidth * 0.08))))
                                .blur(radius: 0.3)
                        }
                        .frame(width: fillWidth, height: max(2, size.height - 4))
                        .padding(.leading, 2)
                        .padding(.vertical, 2)
                        .animation(.easeOut(duration: 0.32), value: fillRatio)
                    }
                }
            }
        }
        .frame(height: 18)
    }
}
