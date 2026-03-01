import Foundation
import UIKit

final class SwordSpriteSheet {
    static let shared = SwordSpriteSheet()

    private var cache: [SwordSpriteID: UIImage] = [:]

    private init() {}

    func image(for id: SwordSpriteID) -> UIImage? {
        if let cached = cache[id] {
            return cached
        }

        guard let sheet = loadSheetImage(), let cg = sheet.cgImage else {
            return nil
        }

        let rect = cropRect(for: id, in: CGSize(width: cg.width, height: cg.height)).integral
        guard let cropped = cg.cropping(to: rect) else {
            return nil
        }

        let image = UIImage(cgImage: cropped, scale: sheet.scale, orientation: .up)
        cache[id] = image
        return image
    }

    private func loadSheetImage() -> UIImage? {
        if let fromBundle = UIImage(named: "swords") {
            return fromBundle
        }

        guard let fileURL = Bundle.main.url(forResource: "swords", withExtension: "png"),
              let data = try? Data(contentsOf: fileURL) else {
            return nil
        }

        return UIImage(data: data)
    }

    private func cropRect(for id: SwordSpriteID, in size: CGSize) -> CGRect {
        let slotIndex: [SwordSpriteID: Int] = [
            .s1: 0,
            .s2: 1,
            .s3: 2,
            .s4: 3,
            .s5: 4,
            .s6: 5,
        ]

        let index = slotIndex[id] ?? 0
        let slotWidth = size.width / 6.0
        let cropWidth = slotWidth * 0.88
        let cropHeight = min(size.height * 0.50, 40)

        let centerX = slotWidth * (CGFloat(index) + 0.5)
        let originX = max(0, min(size.width - cropWidth, centerX - cropWidth / 2))

        return CGRect(x: originX, y: 0, width: cropWidth, height: cropHeight)
    }
}
