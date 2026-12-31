import Foundation
import JS8

/// Wywołanie dekodera C (`Sources/JS8`) - bez stanu wspólnego, można wołać z dowolnej kolejki.
enum JS8Decoder {
    static let sampleRate = 12_000.0
    static let minHz = 100, maxHz = 3_300

    /// `audio`: jeden cykl, mono 12 kHz, od początku cyklu UTC.
    static func decode(_ audio: [Float], speed: JS8Speed, slot: Date, passes: Int = 3) -> [JS8Frame] {
        var results = [js8_result_t](repeating: js8_result_t(), count: 120)
        let n = audio.withUnsafeBufferPointer { a in
            results.withUnsafeMutableBufferPointer { r in
                js8_decode(a.baseAddress, Int32(a.count), speed.rawValue, Int32(minHz), Int32(maxHz), Int32(passes),
                           r.baseAddress, Int32(r.count))
            }
        }
        return (0..<max(0, Int(n))).map { frame(results[$0], speed: speed, slot: slot) }
            .filter { $0.kind != .unknown && !$0.text.isEmpty }
            .sorted { $0.freq < $1.freq }
    }

    private static func frame(_ r: js8_result_t, speed: JS8Speed, slot: Date) -> JS8Frame {
        var f = frame(r.message, speed: speed, slot: slot)
        f.snr = Int(r.snr.rounded())
        f.dt = Double(r.dt)
        f.freq = Double(r.freq)
        f.lowQuality = r.quality < Float(JS8_LOW_QUALITY)
        return f
    }

    static func frame(_ m: js8_message_t, speed: JS8Speed, slot: Date) -> JS8Frame {
        let flags = Int(m.flags)
        return JS8Frame(slot: slot, speed: speed, kind: JS8Frame.Kind(rawValue: m.kind) ?? .unknown,
                        isFirst: flags & 1 != 0, isLast: flags & 2 != 0, text: string(m.text), from: string(m.from),
                        to: string(m.to), command: string(m.command), grid: string(m.grid),
                        report: m.has_report != 0 ? Int(m.report) : nil)
    }

    /// Tablica znaków z C (krotka w Swift) → String.
    private static func string<T>(_ tuple: T) -> String {
        withUnsafeBytes(of: tuple) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
    }
}
