import AppKit
import ClipCore

extension SoundEffect {
    /// 剪貼簿換成新內容（複製成功）就響，不管有沒有記進歷史：排除的 app、密碼、太大的內容也響。
    /// 清空剪貼簿、暫借剪貼簿的工具（文字展開、自動化，帶 Transient 之類的標記）、自己寫入的不響。
    public static func forPoll(_ result: PollResult) -> SoundEffect? {
        switch result {
        case .captured(let captured):
            captured.representations.isEmpty || ClipBuilder.isCleared(captured.representations) ? nil : .copy
        case .skipped(.excludedApp), .secureInput:
            .copy
        case .skipped(.markedType(let marker)):
            marker == "org.nspasteboard.ConcealedType" ? .copy : nil
        case .unchanged, .settling, .selfWrite:
            nil
        }
    }

    /// 從面板貼進去了響「貼上」；只放進剪貼簿（要使用者自己按 ⌘V）響「複製」。
    public static func forPaste(_ outcome: PasteOutcome) -> SoundEffect {
        outcome == .pasted ? .paste : .copy
    }
}

/// 播放音效；設定關掉時不響。
public final class SoundPlayer {
    private let isEnabled: () -> Bool
    private let output: (SoundEffect) -> Void

    public convenience init(isEnabled: @escaping () -> Bool) {
        let bank = SoundBank()
        self.init(isEnabled: isEnabled, output: bank.play)
    }

    init(isEnabled: @escaping () -> Bool, output: @escaping (SoundEffect) -> Void) {
        self.isEnabled = isEnabled
        self.output = output
    }

    public func play(_ effect: SoundEffect) {
        guard isEnabled() else { return }
        output(effect)
    }

    public func play(_ effect: SoundEffect?) {
        if let effect { play(effect) }
    }
}

/// 合成一次、留著重播。連續複製時從頭再播，不疊在一起。
private final class SoundBank {
    /// 合成的峰值是 0.8，播放時壓低音量，提示就好、不要嚇人。
    private static let volume: Float = 0.35
    private var sounds: [SoundEffect: NSSound] = [:]

    func play(_ effect: SoundEffect) {
        let sound = sounds[effect] ?? make(effect)
        sound?.stop()
        sound?.play()
    }

    private func make(_ effect: SoundEffect) -> NSSound? {
        let sound = NSSound(data: SoundSynth.wav(SoundSynth.samples(for: effect)))
        sound?.volume = Self.volume
        sounds[effect] = sound
        return sound
    }
}
