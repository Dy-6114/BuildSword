import Foundation
import AVFoundation
import WatchKit

final class HammerSoundPlayer {
    static let shared = HammerSoundPlayer()

    private var players: [AVAudioPlayer] = []
    private var nextPlayerIndex = 0
    private var prepared = false
    private var lastHapticTime: TimeInterval = 0

    private init() {}

    func play(enabled: Bool, rpm: Int) {
        guard enabled else { return }

        if !prepared {
            prepareIfNeeded()
        }

        let volume: Float
        let rate: Float
        if rpm < 30 {
            volume = 0.35
            rate = 0.92
        } else if rpm <= 60 {
            volume = 0.58
            rate = 1.00
        } else if rpm <= 90 {
            volume = 0.80
            rate = 1.10
        } else {
            volume = 1.00
            rate = 1.20
        }

        if let player = dequeuePlayer() {
            player.volume = volume
            player.rate = rate
            player.currentTime = 0
            player.play()
        } else {
            playFallbackHaptic(for: rpm)
            return
        }

        playFrequencyHapticIfNeeded(for: rpm)
    }

    private func prepareIfNeeded() {
        defer { prepared = true }

        guard let url = Bundle.main.url(forResource: "hammer_hit", withExtension: "wav") else {
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)

            var pool: [AVAudioPlayer] = []
            for _ in 0..<4 {
                let player = try AVAudioPlayer(contentsOf: url)
                player.enableRate = true
                player.volume = 0.8
                player.rate = 1.0
                player.prepareToPlay()
                pool.append(player)
            }
            self.players = pool
        } catch {
            self.players = []
        }
    }

    private func dequeuePlayer() -> AVAudioPlayer? {
        guard !players.isEmpty else { return nil }

        for i in 0..<players.count {
            let index = (nextPlayerIndex + i) % players.count
            if !players[index].isPlaying {
                nextPlayerIndex = (index + 1) % players.count
                return players[index]
            }
        }

        let index = nextPlayerIndex % players.count
        nextPlayerIndex = (index + 1) % players.count
        return players[index]
    }

    private func playFrequencyHapticIfNeeded(for rpm: Int) {
        let now = ProcessInfo.processInfo.systemUptime
        let minGap: TimeInterval
        let haptic: WKHapticType

        if rpm < 30 {
            minGap = 0.20
            haptic = .click
        } else if rpm <= 60 {
            minGap = 0.14
            haptic = .directionUp
        } else if rpm <= 90 {
            minGap = 0.10
            haptic = .start
        } else {
            minGap = 0.08
            haptic = .success
        }

        guard now - lastHapticTime >= minGap else { return }
        lastHapticTime = now
        WKInterfaceDevice.current().play(haptic)
    }

    private func playFallbackHaptic(for rpm: Int) {
        if rpm < 30 {
            WKInterfaceDevice.current().play(.click)
        } else if rpm <= 90 {
            WKInterfaceDevice.current().play(.directionUp)
        } else {
            WKInterfaceDevice.current().play(.success)
        }
    }
}
