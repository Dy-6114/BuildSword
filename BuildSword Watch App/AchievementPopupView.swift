import SwiftUI

struct AchievementPopupView: View {
    let result: ForgeResult
    let onConfirm: () -> Void

    @State private var isPresented = false

    var body: some View {
        GeometryReader { geo in
            let cardWidth = min(172, geo.size.width * 0.90)
            let swordHeight = max(98, min(132, cardWidth * 0.78))
            let badgeSize = max(20, min(26, cardWidth * 0.15))

            ZStack {
                Color.black.opacity(isPresented ? 0.45 : 0)
                    .ignoresSafeArea()

                VStack(spacing: 2) {
                    badgeHeader(size: badgeSize)

                    swordPreview(height: swordHeight)
                        .padding(.bottom, -22)

                    Text(String(format: "得分 %.1f", result.score))
                        .font(.caption)
                        .bold()
                        .padding(.top, -2)

                    Text(result.rank.rawValue)
                        .font(.caption2)
                        .padding(.top, -4)

                    Button("确认") {
                        onConfirm()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color(red: 0.83, green: 0.62, blue: 0.21))
                    .controlSize(.mini)
                    .font(.caption2)
                    .frame(width: 46)
                    .padding(.top, -2)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .frame(width: cardWidth)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(red: 0.12, green: 0.11, blue: 0.09))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.white.opacity(0.12), lineWidth: 1)
                )
                .offset(y: -geo.size.height * 0.16)
                .scaleEffect(isPresented ? 1.0 : 0.72)
                .opacity(isPresented ? 1.0 : 0)
                .animation(.spring(response: 0.35, dampingFraction: 0.78), value: isPresented)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear {
            isPresented = true
        }
    }

    private func badgeHeader(size: CGFloat) -> some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color(red: 0.98, green: 0.82, blue: 0.36),
                            Color(red: 0.72, green: 0.53, blue: 0.16)
                        ],
                        center: .center,
                        startRadius: 2,
                        endRadius: size * 0.66
                    )
                )
                .frame(width: size, height: size)

            Image(systemName: "medal.fill")
                .font(.system(size: size * 0.42, weight: .bold))
                .foregroundStyle(Color.white.opacity(0.95))
        }
    }

    private func swordPreview(height: CGFloat) -> some View {
        Group {
            if let image = SwordSpriteSheet.shared.image(for: SwordCatalog.spriteID(for: result.rank)) {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.none)
                    .scaledToFit()
                    .frame(height: height)
            } else {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.white.opacity(0.08))
                    .frame(height: height)
            }
        }
    }
}
