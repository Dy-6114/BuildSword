import Foundation
import CoreMotion
import Combine
import simd

final class MotionCaptureService: ObservableObject {
    @Published var strokeCount: Int = 0
    @Published var rpm: Int = 0
    @Published var slowStrokeCount: Int = 0
    @Published var fastStrokeCount: Int = 0
    @Published var cadenceCV: Double = 0
    @Published var strikeTick: Int = 0
    @Published var strikeRPM: Int = 0

    @Published var directionSummary: String = "(0.00, 0.00, 1.00)"
    @Published var currentAmplitude: Double = 0
    @Published var dynamicPeakThreshold: Double = 0.18
    @Published var dynamicValleyThreshold: Double = -0.18

    var slowFastRatio: Double {
        if fastStrokeCount == 0 {
            return slowStrokeCount > 0 ? 99 : 0
        }
        return Double(slowStrokeCount) / Double(fastStrokeCount)
    }

    private enum Extreme {
        case peak
        case valley
    }

    private let motionManager = CMMotionManager()

    private var startedAt: Date?
    private var lastStrokeTime: Date = .distantPast
    private var lastPeakEventTime: Date = .distantPast
    private var lastValleyEventTime: Date = .distantPast

    private var lastExtreme: Extreme?
    private var halfCycleArmed = false
    private var canTriggerPeak = true
    private var canTriggerValley = true

    private var isCalibrating = false
    private var calibrationEndTime: Date = .distantPast
    private var calibrationVectors: [SIMD3<Double>] = []

    private var projectedWindow: [Double] = []
    private var instantRPMs: [Double] = []
    private var motionWindow: [(Date, SIMD3<Double>)] = []

    private var projectionDirection = SIMD3<Double>(0, 0, 1)
    private var lastDirectionEvalTime: Date = .distantPast

    private let calibrationSeconds: TimeInterval = 2.0
    private let minHalfCycle: TimeInterval = 0.10
    private let minFullCycleGap: TimeInterval = 0.26

    private let directionWindowSeconds: TimeInterval = 1.2
    private let directionEvalInterval: TimeInterval = 0.25
    private let directionSmoothingAlpha: Double = 0.2
    private let minDirectionEnergy: Double = 0.05
    private let directionResetAngleThreshold: Double = 0.95 // about 54 deg

    func start() {
        guard motionManager.isDeviceMotionAvailable else { return }

        strokeCount = 0
        rpm = 0
        slowStrokeCount = 0
        fastStrokeCount = 0
        cadenceCV = 0
        strikeTick = 0
        strikeRPM = 0

        currentAmplitude = 0
        dynamicPeakThreshold = 0.18
        dynamicValleyThreshold = -0.18

        projectionDirection = SIMD3<Double>(0, 0, 1)
        directionSummary = Self.formatDirection(projectionDirection)

        startedAt = Date()
        lastStrokeTime = .distantPast
        lastPeakEventTime = .distantPast
        lastValleyEventTime = .distantPast

        lastExtreme = nil
        halfCycleArmed = false
        canTriggerPeak = true
        canTriggerValley = true

        isCalibrating = true
        calibrationEndTime = Date().addingTimeInterval(calibrationSeconds)
        calibrationVectors.removeAll(keepingCapacity: true)

        projectedWindow.removeAll(keepingCapacity: true)
        instantRPMs.removeAll(keepingCapacity: true)
        motionWindow.removeAll(keepingCapacity: true)

        lastDirectionEvalTime = .distantPast

        motionManager.deviceMotionUpdateInterval = 1.0 / 50.0
        motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self, let motion else { return }
            self.handle(motion: motion, now: Date())
        }
    }

    func stop() {
        motionManager.stopDeviceMotionUpdates()
    }

    private func handle(motion: CMDeviceMotion, now: Date) {
        let vector = SIMD3<Double>(
            motion.userAcceleration.x,
            motion.userAcceleration.y,
            motion.userAcceleration.z
        )

        if isCalibrating {
            calibrationVectors.append(vector)
            if now >= calibrationEndTime {
                let initial = principalDirection(from: calibrationVectors, seed: projectionDirection)
                projectionDirection = alignDirection(initial, with: projectionDirection)
                directionSummary = Self.formatDirection(projectionDirection)
                isCalibrating = false
                lastDirectionEvalTime = now
            } else {
                return
            }
        }

        motionWindow.append((now, vector))
        let cutoff = now.addingTimeInterval(-directionWindowSeconds)
        motionWindow.removeAll { $0.0 < cutoff }

        if now.timeIntervalSince(lastDirectionEvalTime) >= directionEvalInterval {
            updateProjectionDirection(now: now)
            lastDirectionEvalTime = now
        }

        let projected = simd_dot(vector, projectionDirection)
        updateDynamicThresholds(with: projected)
        handleCycle(value: projected, now: now)
    }

    private func updateProjectionDirection(now: Date) {
        let vectors = motionWindow.map { $0.1 }
        let energy = windowEnergy(vectors)

        // Risk mitigation: freeze direction when motion energy is too low.
        guard energy >= minDirectionEnergy else { return }

        let rawDirection = principalDirection(from: vectors, seed: projectionDirection)
        var aligned = alignDirection(rawDirection, with: projectionDirection)
        aligned = normalizeOrFallback(aligned, fallback: projectionDirection)

        let smoothed = normalizeOrFallback(
            projectionDirection * (1.0 - directionSmoothingAlpha) + aligned * directionSmoothingAlpha,
            fallback: projectionDirection
        )

        // Risk mitigation: if direction changed abruptly, reset cycle state.
        let cosine = max(-1.0, min(1.0, simd_dot(smoothed, projectionDirection)))
        let angle = acos(cosine)
        if angle > directionResetAngleThreshold {
            resetCycleState(at: now)
        }

        projectionDirection = smoothed
        directionSummary = Self.formatDirection(projectionDirection)
    }

    private func principalDirection(from vectors: [SIMD3<Double>], seed: SIMD3<Double>) -> SIMD3<Double> {
        guard vectors.count >= 6 else { return seed }

        let mean = vectors.reduce(SIMD3<Double>(repeating: 0), +) / Double(vectors.count)

        var c00 = 0.0, c01 = 0.0, c02 = 0.0
        var c11 = 0.0, c12 = 0.0, c22 = 0.0

        for v in vectors {
            let d = v - mean
            c00 += d.x * d.x
            c01 += d.x * d.y
            c02 += d.x * d.z
            c11 += d.y * d.y
            c12 += d.y * d.z
            c22 += d.z * d.z
        }

        let invN = 1.0 / Double(vectors.count)
        c00 *= invN
        c01 *= invN
        c02 *= invN
        c11 *= invN
        c12 *= invN
        c22 *= invN

        func multiply(_ x: SIMD3<Double>) -> SIMD3<Double> {
            SIMD3<Double>(
                c00 * x.x + c01 * x.y + c02 * x.z,
                c01 * x.x + c11 * x.y + c12 * x.z,
                c02 * x.x + c12 * x.y + c22 * x.z
            )
        }

        var v = normalizeOrFallback(seed, fallback: SIMD3<Double>(0, 0, 1))
        for _ in 0..<8 {
            v = normalizeOrFallback(multiply(v), fallback: v)
        }
        return v
    }

    private func alignDirection(_ candidate: SIMD3<Double>, with reference: SIMD3<Double>) -> SIMD3<Double> {
        if simd_dot(candidate, reference) < 0 {
            return -candidate
        }
        return candidate
    }

    private func normalizeOrFallback(_ vector: SIMD3<Double>, fallback: SIMD3<Double>) -> SIMD3<Double> {
        let len = simd_length(vector)
        if len > 1e-8 {
            return vector / len
        }
        let fallbackLen = simd_length(fallback)
        if fallbackLen > 1e-8 {
            return fallback / fallbackLen
        }
        return SIMD3<Double>(0, 0, 1)
    }

    private func windowEnergy(_ vectors: [SIMD3<Double>]) -> Double {
        guard vectors.count >= 6 else { return 0 }
        let sum = vectors.reduce(0.0) { partial, v in
            partial + simd_dot(v, v)
        }
        return sqrt(sum / Double(vectors.count))
    }

    private func updateDynamicThresholds(with value: Double) {
        projectedWindow.append(value)
        if projectedWindow.count > 75 {
            projectedWindow.removeFirst(projectedWindow.count - 75)
        }

        let amp = amplitude(of: projectedWindow)
        currentAmplitude = amp

        let base = max(0.12, amp * 0.35)
        dynamicPeakThreshold = base
        dynamicValleyThreshold = -base
    }

    private func handleCycle(value: Double, now: Date) {
        let peak = dynamicPeakThreshold
        let valley = dynamicValleyThreshold
        let neutralBand = max(0.04, peak * 0.40)

        if !canTriggerPeak, value <= neutralBand {
            canTriggerPeak = true
        }
        if !canTriggerValley, value >= -neutralBand {
            canTriggerValley = true
        }

        let hitPeak = canTriggerPeak && value >= peak && now.timeIntervalSince(lastPeakEventTime) >= minHalfCycle
        let hitValley = canTriggerValley && value <= valley && now.timeIntervalSince(lastValleyEventTime) >= minHalfCycle

        if hitPeak {
            canTriggerPeak = false
            lastPeakEventTime = now
            processExtreme(.peak, now: now)
        }

        if hitValley {
            canTriggerValley = false
            lastValleyEventTime = now
            processExtreme(.valley, now: now)
        }
    }

    private func processExtreme(_ extreme: Extreme, now: Date) {
        if let last = lastExtreme, last != extreme {
            if halfCycleArmed {
                recordStroke(now: now)
                halfCycleArmed = false
            } else {
                halfCycleArmed = true
            }
        }

        lastExtreme = extreme
    }

    private func resetCycleState(at now: Date) {
        lastExtreme = nil
        halfCycleArmed = false
        canTriggerPeak = true
        canTriggerValley = true
        lastPeakEventTime = now
        lastValleyEventTime = now
        projectedWindow.removeAll(keepingCapacity: true)
        currentAmplitude = 0
        dynamicPeakThreshold = 0.18
        dynamicValleyThreshold = -0.18
    }

    private func recordStroke(now: Date) {
        guard now.timeIntervalSince(lastStrokeTime) >= minFullCycleGap else { return }

        let gap = now.timeIntervalSince(lastStrokeTime)
        strokeCount += 1
        strikeTick &+= 1

        if lastStrokeTime != .distantPast, gap > 0 {
            let instantRPM = 60.0 / gap
            strikeRPM = Int(instantRPM.rounded())
            recordInstantRPM(instantRPM)

            if instantRPM >= 30, instantRPM <= 55 {
                slowStrokeCount += 1
            } else if instantRPM > 90 {
                fastStrokeCount += 1
            }
        }

        lastStrokeTime = now
        updateAverageRPM(now: now)
    }

    private func updateAverageRPM(now: Date) {
        guard let startedAt else { return }
        let minutes = max(now.timeIntervalSince(startedAt) / 60.0, 1.0 / 60.0)
        rpm = Int(Double(strokeCount) / minutes)
    }

    private func recordInstantRPM(_ value: Double) {
        guard value.isFinite, value > 0 else { return }
        instantRPMs.append(value)
        if instantRPMs.count > 300 {
            instantRPMs.removeFirst(instantRPMs.count - 300)
        }
        cadenceCV = computeCV(instantRPMs)
    }

    private func computeCV(_ samples: [Double]) -> Double {
        guard samples.count >= 6 else { return 0 }
        let mean = samples.reduce(0, +) / Double(samples.count)
        guard mean > 0 else { return 0 }
        let variance = samples.reduce(0) { partial, sample in
            partial + pow(sample - mean, 2)
        } / Double(samples.count)
        let std = sqrt(variance)
        return std / mean
    }

    private func amplitude(of values: [Double]) -> Double {
        guard let minV = values.min(), let maxV = values.max() else { return 0 }
        return maxV - minV
    }

    private static func formatDirection(_ direction: SIMD3<Double>) -> String {
        String(format: "(%.2f, %.2f, %.2f)", direction.x, direction.y, direction.z)
    }
}
