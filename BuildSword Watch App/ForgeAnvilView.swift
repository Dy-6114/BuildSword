import SwiftUI

enum HammerStrikePhase {
    case idle
    case lift
    case hit
    case recover
}

struct ForgeAnvilView: View {
    let stage: ForgeStage
    let progress: Double
    let hammerPhase: HammerStrikePhase

    private let plateAspect: CGFloat = 2368.0 / 1792.0
    private let hammerAspect: CGFloat = 2336.0 / 1824.0
    private let swordAspect: CGFloat = 14.0 / 52.0

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let plateHeight = size.height * 1.08
            let plateWidth = plateHeight * plateAspect
            let plateOrigin = CGPoint(
                x: (size.width - plateWidth) / 2,
                y: (size.height - plateHeight) / 2 - size.height * 0.03
            )
            let plateRect = CGRect(origin: plateOrigin, size: CGSize(width: plateWidth, height: plateHeight))

            let feltCenter = CGPoint(
                x: plateRect.minX + plateRect.width * 0.50,
                y: plateRect.minY + plateRect.height * 0.548
            )

            let swordRect = forgeSwordRect(plateRect: plateRect, center: feltCenter)
            let contact = CGPoint(
                x: swordRect.midX,
                y: swordRect.minY + swordRect.height * 0.24
            )

            ZStack(alignment: .topLeading) {
                Color.clear

                Image("ironPlat")
                    .resizable()
                    .interpolation(.none)
                    .scaledToFit()
                    .frame(width: plateWidth, height: plateHeight)
                    .position(x: plateRect.midX, y: plateRect.midY)

                forgeSword(rect: swordRect)
                hammerImage(plateRect: plateRect, contact: contact)

                if hammerPhase == .hit || hammerPhase == .recover {
                    sparks(at: contact, plateRect: plateRect)
                }
            }
        }
        .frame(height: 160)
    }

    private func forgeSwordRect(plateRect: CGRect, center: CGPoint) -> CGRect {
        let swordHeight = plateRect.height * 0.33
        let swordWidth = swordHeight * swordAspect

        return CGRect(
            x: center.x - swordWidth / 2,
            y: center.y - swordHeight * 0.56,
            width: swordWidth,
            height: swordHeight
        )
    }

    private func forgeSword(rect: CGRect) -> some View {
        Group {
            if let img = SwordSpriteSheet.shared.image(for: SwordCatalog.forgeDefaultSword) {
                Image(uiImage: img)
                    .resizable()
                    .interpolation(.none)
                    .scaledToFit()
                    .frame(width: rect.width, height: rect.height)
                    .position(x: rect.midX, y: rect.midY)
            } else {
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.gray.opacity(0.8))
                    .frame(width: rect.width * 0.8, height: rect.height)
                    .position(x: rect.midX, y: rect.midY)
            }
        }
    }

    private func hammerImage(plateRect: CGRect, contact: CGPoint) -> some View {
        let hammerWidth = plateRect.width * 0.32
        let hammerHeight = hammerWidth / hammerAspect

        // Anchor the image by hammer-head hit point so contact aligns with sword.
        let hammerHitAnchorX: CGFloat = 0.78
        let hammerHitAnchorY: CGFloat = 0.54

        let hitOriginX = contact.x - hammerWidth * hammerHitAnchorX
        let hitOriginY = contact.y - hammerHeight * hammerHitAnchorY

        let yOffset: CGFloat
        let angle: Double
        switch hammerPhase {
        case .idle:
            yOffset = -hammerHeight * 0.18
            angle = -2
        case .lift:
            yOffset = -hammerHeight * 0.30
            angle = -8
        case .hit:
            yOffset = 0
            angle = 1
        case .recover:
            yOffset = -hammerHeight * 0.10
            angle = -3
        }

        return Image("hammer")
            .resizable()
            .interpolation(.none)
            .scaledToFit()
            .frame(width: hammerWidth, height: hammerHeight)
            .rotationEffect(.degrees(angle), anchor: .center)
            .position(
                x: hitOriginX + hammerWidth / 2,
                y: hitOriginY + yOffset + hammerHeight / 2
            )
    }

    private func sparks(at contact: CGPoint, plateRect: CGRect) -> some View {
        let base = max(1.4, plateRect.width * 0.007)

        return ZStack {
            spark(x: contact.x + base * 1.2, y: contact.y + base * 0.8, size: base * 1.4)
            spark(x: contact.x + base * 2.5, y: contact.y - base * 0.6, size: base * 1.2)
            spark(x: contact.x + base * 3.3, y: contact.y + base * 1.1, size: base)
            spark(x: contact.x + base * 1.7, y: contact.y - base * 1.2, size: base * 0.9)
        }
    }

    private func spark(x: CGFloat, y: CGFloat, size: CGFloat) -> some View {
        Rectangle()
            .fill(Color(red: 1.0, green: 0.81, blue: 0.35))
            .frame(width: size, height: size)
            .position(x: x, y: y)
    }
}
