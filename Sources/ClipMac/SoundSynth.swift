import Foundation

/// 複製、貼上的音效，執行時合成，不帶音檔（也就沒有授權問題）。純 Foundation，方便單獨編譯出來試聽。
public enum SoundEffect: CaseIterable, Sendable {
    /// 兩聲帶玻璃泛音的短撥弦，往上跳五度（C6 → G6），起音時音高稍微往上滑：「記到了」。
    case copy
    /// 一聲從 D6 快速滑落到 D5 的「啵」，像把東西放下去。
    case paste
}

enum SoundSynth {
    static let sampleRate = 44_100.0
    /// 合成後正規化到的峰值；實際音量由播放端的 volume 決定。
    static let peak: Float = 0.8

    static func samples(for effect: SoundEffect) -> [Float] {
        switch effect {
        case .copy:
            render(duration: 0.18, fadeOut: 0.04, voices: [
                Voice(start: 0, pitch: .riseTo(1046.5), decay: 0.035, gain: 0.8),
                Voice(start: 0.05, pitch: .riseTo(1568.0), decay: 0.05, gain: 1),
            ])
        case .paste:
            render(duration: 0.1, fadeOut: 0.03, voices: [
                Voice(start: 0, pitch: .fall(from: 1174.7, to: 587.3), decay: 0.03, gain: 1),
            ])
        }
    }

    /// 16-bit PCM 單聲道 WAV；超出 ±1 的樣本夾住。
    static func wav(_ samples: [Float], sampleRate: Double = sampleRate) -> Data {
        let dataSize = UInt32(samples.count * 2)
        var data = Data(capacity: 44 + Int(dataSize))
        func append(_ string: String) { data.append(contentsOf: Array(string.utf8)) }
        func append<T: FixedWidthInteger>(_ value: T) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        append("RIFF"); append(36 + dataSize); append("WAVE")
        append("fmt "); append(UInt32(16)); append(UInt16(1)); append(UInt16(1))
        append(UInt32(sampleRate)); append(UInt32(sampleRate) * 2); append(UInt16(2)); append(UInt16(16))
        append("data"); append(dataSize)
        for sample in samples {
            append(Int16((max(-1, min(1, sample)) * Float(Int16.max)).rounded()))
        }
        return data
    }

    // MARK: 合成

    private enum Pitch {
        /// 從低 4% 的地方很快滑到目標音高。
        case riseTo(Double)
        /// 從 `from` 以指數曲線滑落到 `to`。
        case fall(from: Double, to: Double)

        func frequency(at t: Double) -> Double {
            switch self {
            case .riseTo(let f): f * (1 - 0.04 * exp(-t / 0.008))
            case .fall(let from, let to): to + (from - to) * exp(-t / 0.012)
            }
        }
    }

    private struct Voice {
        let start: Double
        let pitch: Pitch
        /// 主音量衰減的時間常數（秒）。
        let decay: Double
        let gain: Double
    }

    /// 泛音：倍頻比、音量、衰減速度（相對主音）。2.76 是玻璃杯、鐘的非整數倍泛音，聽起來亮而不刺。
    private static let partials: [(ratio: Double, gain: Double, decayScale: Double)] = [
        (1, 1, 1), (2, 0.22, 0.6), (2.76, 0.12, 0.35),
    ]

    private static func render(duration: Double, fadeOut: Double, voices: [Voice]) -> [Float] {
        let count = Int(duration * sampleRate)
        var output = [Double](repeating: 0, count: count)
        for voice in voices {
            let first = Int(voice.start * sampleRate)
            var phases = [Double](repeating: 0, count: partials.count)
            for index in first..<count {
                let t = Double(index - first) / sampleRate
                let attack = t < 0.003 ? sin(.pi / 2 * t / 0.003) : 1
                let f = voice.pitch.frequency(at: t)
                var value = 0.0
                for (p, partial) in partials.enumerated() {
                    value += sin(phases[p]) * partial.gain * exp(-t / (voice.decay * partial.decayScale))
                    // 頻率會變，相位用累加的，才不會有斷點。
                    phases[p] += 2 * .pi * f * partial.ratio / sampleRate
                }
                output[index] += value * attack * voice.gain
            }
        }
        // 最後一段用半個餘弦淡出到 0，結尾不會有爆音。
        let fadeCount = Int(fadeOut * sampleRate)
        for i in 0..<fadeCount {
            let index = count - fadeCount + i
            output[index] *= 0.5 * (1 + cos(.pi * Double(i + 1) / Double(fadeCount)))
        }
        let maximum = output.map(abs).max() ?? 1
        return output.map { Float($0 / maximum) * peak }
    }
}
