//
//  ContentView.swift
//  BuildYourSword Watch App
//
//  Created by Yifan Dong on 1/3/2026.
//

import Foundation
import SwiftUI
import Combine

enum ForgeStage: String {
    case billet = "原坯"
    case blank = "剑胚"
    case finished = "成剑"
}

private struct PendingSession {
    let duration: TimeInterval
    let strokes: Int
    let avgRPM: Int
}

struct ContentView: View {
    @StateObject private var motion = MotionCaptureService()
    @StateObject private var recordStore = ForgeRecordStore()

    @AppStorage("hammerSoundEnabled") private var hammerSoundEnabled = true
    private let soundPlayer = HammerSoundPlayer.shared

    @State private var selectedPage = 1
    @State private var isForging = false
    @State private var startTime: Date?
    @State private var elapsed: TimeInterval = 0
    @State private var hammerPhase: HammerStrikePhase = .idle
    @State private var strikeAnimationToken = UUID()

    @State private var pendingResult: ForgeResult?
    @State private var pendingSession: PendingSession?
    @State private var showAchievementPopup = false

    private var count: Int { motion.strokeCount }

    var body: some View {
        TabView(selection: $selectedPage) {
            CabinetView(records: recordStore.records) { id in
                recordStore.deleteRecord(id: id)
            }
                .tag(0)

            forgePage
                .tag(1)
        }
        .tabViewStyle(.page(indexDisplayMode: .automatic))
        .onChange(of: motion.strikeTick) { _, _ in
            triggerStrikePulse()
            let audioRPM = motion.strikeRPM > 0 ? motion.strikeRPM : motion.rpm
            soundPlayer.play(enabled: hammerSoundEnabled, rpm: audioRPM)
        }
        .overlay {
            if showAchievementPopup, let result = pendingResult {
                AchievementPopupView(result: result) {
                    confirmAchievement()
                }
                .transition(.opacity)
                .zIndex(3)
            }
        }
    }

    private var forgePage: some View {
        TimelineView(.periodic(from: .now, by: 0.2)) { context in
            let liveElapsed = displayedElapsed(at: context.date)
            let progress = forgeProgress(for: liveElapsed)
            let stage = forgeStage(for: progress)

            VStack(spacing: 2) {
                ForgeAnvilView(stage: stage, progress: progress, hammerPhase: hammerPhase)

                StrikeStatusBarView(rpm: motion.rpm, isForging: isForging)
                    .padding(.top, -7)

                HStack(spacing: 6) {
                    Button {
                        hammerSoundEnabled.toggle()
                    } label: {
                        Image(systemName: hammerSoundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                            .font(.caption2)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    .tint(hammerSoundEnabled ? .green : .gray)

                    Button(isForging ? "停止" : "开始") {
                        if isForging {
                            stopForge()
                        } else {
                            startForge()
                        }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    .font(.caption2)
                    .frame(width: 64)
                    .disabled(showAchievementPopup)
                }
                .padding(.top, -1)
            }
            .padding(.horizontal, 8)
        }
    }

    private func startForge() {
        isForging = true
        startTime = Date()
        elapsed = 0
        pendingResult = nil
        pendingSession = nil
        hammerPhase = .idle
        motion.start()
    }

    private func stopForge() {
        isForging = false
        updateElapsed()
        motion.stop()
        hammerPhase = .idle

        let result = ScoreEngine.evaluate(
            duration: elapsed,
            strokeCount: count,
            avgRPM: motion.rpm,
            slowStrokeCount: motion.slowStrokeCount,
            fastStrokeCount: motion.fastStrokeCount,
            cadenceCV: motion.cadenceCV
        )

        pendingResult = result
        pendingSession = PendingSession(
            duration: elapsed,
            strokes: count,
            avgRPM: motion.rpm
        )

        withAnimation(.easeInOut(duration: 0.2)) {
            showAchievementPopup = true
        }
    }

    private func confirmAchievement() {
        guard let pendingSession, let pendingResult else {
            showAchievementPopup = false
            return
        }

        recordStore.recordSession(
            duration: pendingSession.duration,
            strokes: pendingSession.strokes,
            avgRPM: pendingSession.avgRPM,
            result: pendingResult
        )

        withAnimation(.easeInOut(duration: 0.2)) {
            showAchievementPopup = false
        }

        self.pendingResult = nil
        self.pendingSession = nil
        self.elapsed = 0
        self.startTime = nil
        self.selectedPage = 1
    }

    private func updateElapsed() {
        guard let start = startTime else { return }
        elapsed = Date().timeIntervalSince(start)
    }

    private func displayedElapsed(at date: Date) -> TimeInterval {
        guard isForging, let start = startTime else { return elapsed }
        return date.timeIntervalSince(start)
    }

    private func forgeProgress(for liveElapsed: TimeInterval) -> Double {
        let target = max(recordStore.targetDuration, 1)
        return min(1.0, max(0, liveElapsed / target))
    }

    private func forgeStage(for progress: Double) -> ForgeStage {
        switch progress {
        case 0..<0.65:
            return .billet
        case 0.65..<1.0:
            return .blank
        default:
            return .finished
        }
    }

    private func triggerStrikePulse() {
        guard isForging else { return }

        let token = UUID()
        strikeAnimationToken = token

        withAnimation(.easeOut(duration: 0.05)) {
            hammerPhase = .lift
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            guard strikeAnimationToken == token else { return }
            withAnimation(.easeIn(duration: 0.07)) {
                hammerPhase = .hit
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.13) {
            guard strikeAnimationToken == token else { return }
            withAnimation(.easeOut(duration: 0.10)) {
                hammerPhase = .recover
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) {
            guard strikeAnimationToken == token else { return }
            withAnimation(.easeIn(duration: 0.08)) {
                hammerPhase = .idle
            }
        }
    }
}

#Preview {
    ContentView()
}
