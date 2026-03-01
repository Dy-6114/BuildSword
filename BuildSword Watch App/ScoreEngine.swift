import Foundation

enum SwordRank: String {
    case iron = "粗铁剑"
    case steel = "精钢剑"
    case silver = "银纹剑"
    case gold = "金曜剑"
    case legendary = "传说之剑"
}

struct ForgeResult {
    let score: Double
    let rank: SwordRank
    let lengthLevel: Int
    let effectLevel: Int
}

enum ScoreEngine {
    private static let t0 = 1.5
    private static let tAvg = 6.0
    private static let tKnee = 30.0
    private static let rpmCenter = 55.0
    private static let rpmMinEarly = 30.0
    private static let ratioTarget = 3.0

    static func evaluate(
        duration: TimeInterval,
        strokeCount: Int,
        avgRPM: Int,
        slowStrokeCount: Int,
        fastStrokeCount: Int,
        cadenceCV: Double
    ) -> ForgeResult {
        let minutes = duration / 60.0
        let rpm = Double(avgRPM)

        let timeBase = timeBaseScore(minutes: minutes)
        let rhythm = rhythmBonus(minutes: minutes, rpm: rpm)
        let ratio = ratioBonus(slowCount: slowStrokeCount, fastCount: fastStrokeCount)
        let penalty = earlyLowRPMPenalty(minutes: minutes, rpm: rpm, strokeCount: strokeCount)
            + stabilityPenalty(cadenceCV, strokeCount: strokeCount)

        let rawScore = timeBase + rhythm + ratio - penalty
        let score = min(99.9, max(0.0, rawScore))

        let rank: SwordRank
        switch score {
        case 0..<30: rank = .iron
        case 30..<50: rank = .steel
        case 50..<70: rank = .silver
        case 70..<90: rank = .gold
        default: rank = .legendary
        }

        let lengthLevel = max(1, min(5, Int(score / 20.0) + 1))
        let effectLevel = max(0, min(4, Int((score - 20.0) / 20.0)))

        return ForgeResult(score: score, rank: rank, lengthLevel: lengthLevel, effectLevel: effectLevel)
    }

    private static func timeBaseScore(minutes: Double) -> Double {
        if minutes <= t0 {
            let x = normalized(minutes, 0, t0)
            return 4 + (12 - 4) * smoothstep(x)
        }

        if minutes <= tAvg {
            let x = normalized(minutes, t0, tAvg)
            return 12 + (50 - 12) * smoothstep(x)
        }

        if minutes <= tKnee {
            let x = normalized(minutes, tAvg, tKnee)
            return 50 + (78 - 50) * (1 - exp(-2.0 * x)) / (1 - exp(-2.0))
        }

        let tail = 78 + (96 - 78) * (1 - exp(-0.12 * (minutes - tKnee)))
        return min(96, tail)
    }

    private static func rhythmBonus(minutes: Double, rpm: Double) -> Double {
        let sigma = 14.0
        let quality = exp(-pow((rpm - rpmCenter) / sigma, 2))
        let weight = minutes < tAvg ? 6.0 : 8.0
        return weight * quality
    }

    private static func ratioBonus(slowCount: Int, fastCount: Int) -> Double {
        let sampleCount = slowCount + fastCount
        guard sampleCount > 0 else { return 0 }

        if sampleCount < 12 {
            return 1.5 * (Double(sampleCount) / 12.0)
        }

        let ratio = (Double(slowCount) + 2.0) / (Double(fastCount) + 1.0)
        let tau = 0.55
        let quality = exp(-pow((log(ratio) - log(ratioTarget)) / tau, 2) / 2.0)
        return 8.0 * quality
    }

    private static func earlyLowRPMPenalty(minutes: Double, rpm: Double, strokeCount: Int) -> Double {
        let durationSeconds = minutes * 60.0
        guard durationSeconds >= 8 else { return 0 }
        guard strokeCount >= 8 else { return 0 }
        guard minutes < tAvg else { return 0 }
        guard rpm < rpmMinEarly else { return 0 }

        let rpmDeficit = (rpmMinEarly - rpm) / rpmMinEarly
        let earlyWeight = 1.0 - normalized(minutes, 0, tAvg)
        return 18.0 * rpmDeficit * earlyWeight
    }

    private static func stabilityPenalty(_ cadenceCV: Double, strokeCount: Int) -> Double {
        guard strokeCount >= 12 else { return 0 }
        if cadenceCV <= 0.45 {
            return 0
        }
        let excess = min(0.35, cadenceCV - 0.45)
        return (excess / 0.35) * 10.0
    }

    private static func normalized(_ x: Double, _ low: Double, _ high: Double) -> Double {
        guard high > low else { return 0 }
        return min(1, max(0, (x - low) / (high - low)))
    }

    private static func smoothstep(_ x: Double) -> Double {
        x * x * (3 - 2 * x)
    }
}
