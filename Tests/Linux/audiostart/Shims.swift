import Foundation

// Zamienniki AVFoundation: silnik, którego uruchomienie może trwać, nie udać się albo nigdy nie wrócić.
func L(_ key: String, _ args: Any...) -> String {
    args.enumerated().reduce(key) { $0.replacingOccurrences(of: "{\($1.offset + 1)}", with: "\($1.element)") }
}
typealias AudioDeviceID = UInt32
typealias AVAudioFrameCount = UInt32
struct AudioDevice: Hashable, Sendable { let id: AudioDeviceID }
enum AudioDevices {
    static func isAlive(_ id: AudioDeviceID) -> Bool { !Fake.dead.contains(id) }
    static func all(input: Bool) -> [AudioDevice] { [] }
}

enum Fake {
    nonisolated(unsafe) static var dead: Set<AudioDeviceID> = []
    nonisolated(unsafe) static var hangs = 0                 // tyle najbliższych odczytów inputNode nie wróci
    nonisolated(unsafe) static var release = false           // koniec zawieszenia
    nonisolated(unsafe) static var delay = 0.0
    nonisolated(unsafe) static var captures: [AVAudioEngine] = []        // silniki, które ruszyły z odczytem próbek
    nonisolated(unsafe) static var mainThreadCalls = 0
    static func touch() { if Thread.isMainThread { mainThreadCalls += 1 } }
}

final class AVAudioFormat { let sampleRate = 48000.0, channelCount: UInt32 = 1, isInterleaved = false }
final class AVAudioPCMBuffer {
    let format: AVAudioFormat
    var frameLength: AVAudioFrameCount
    let floatChannelData: UnsafeMutablePointer<UnsafeMutablePointer<Float>>?
    init?(pcmFormat: AVAudioFormat, frameCapacity: AVAudioFrameCount) {
        format = pcmFormat; frameLength = frameCapacity
        floatChannelData = .allocate(capacity: 1)
        floatChannelData![0] = .allocate(capacity: Int(frameCapacity))
        floatChannelData![0].initialize(repeating: 0.1, count: Int(frameCapacity))
    }
}
final class AVAudioPlayerNode {
    var scheduled = 0
    func play() { Fake.touch() }
    func stop() { Fake.touch() }
    func scheduleBuffer(_ buffer: AVAudioPCMBuffer, completionHandler: @escaping () -> Void) { scheduled += 1; completionHandler() }
}
final class FakeUnit { var device: AudioDeviceID = 0; func setDeviceID(_ id: AudioDeviceID) throws { Fake.touch(); device = id } }
final class AVAudioInputNode {
    let auAudioUnit = FakeUnit()
    var tap: ((AVAudioPCMBuffer, Int) -> Void)?
    func outputFormat(forBus: Int) -> AVAudioFormat { AVAudioFormat() }
    func installTap(onBus: Int, bufferSize: AVAudioFrameCount, format: AVAudioFormat?, block: @escaping (AVAudioPCMBuffer, Int) -> Void) { tap = block }
    func removeTap(onBus: Int) { Fake.touch(); tap = nil }
}
final class FakeMixer { var outputVolume: Float = 1 }
struct FakeOutput { let auAudioUnit = FakeUnit() }
final class AVAudioEngine: NSObject {
    private let input = AVAudioInputNode()
    let outputNode = FakeOutput(), mainMixerNode = FakeMixer()
    private(set) var isRunning = false
    var inputNode: AVAudioInputNode {
        Fake.touch()
        if Fake.hangs > 0 {
            Fake.hangs -= 1
            while !Fake.release { usleep(5000) }
        }
        if Fake.delay > 0 { usleep(UInt32(Fake.delay * 1_000_000)) }
        return input
    }
    var device: AudioDeviceID { input.auAudioUnit.device }
    var hasTap: Bool { input.tap != nil }
    func attach(_ node: AVAudioPlayerNode) {}
    func connect(_ node: AVAudioPlayerNode, to: FakeMixer, format: AVAudioFormat?) {}
    func prepare() {}
    func start() throws { Fake.touch(); isRunning = true; if hasTap { Fake.captures.append(self) } }
    func stop() { Fake.touch(); isRunning = false }
    func deliver() { input.tap?(AVAudioPCMBuffer(pcmFormat: AVAudioFormat(), frameCapacity: 64)!, 0) }
}
extension Notification.Name { static let AVAudioEngineConfigurationChange = Notification.Name("AVAudioEngineConfigurationChange") }

final class AudioDenoiser { func process(_ d: UnsafeMutablePointer<Float>, count: Int, sampleRate: Double) -> Bool { false } }
struct TXEqualizer { mutating func process(_ d: UnsafeMutablePointer<Float>, count: Int, gains: [Double], sampleRate: Double) {} }
final class TXEqualizerConfig: @unchecked Sendable { static let shared = TXEqualizerConfig(); let activeGains: [Double]? = nil }
@MainActor final class Levels { func update(rx: Float) {}; func update(tx: Float) {} }
final class Analyzer { func reset() {} }
typealias CFAbsoluteTime = Double
func CFAbsoluteTimeGetCurrent() -> CFAbsoluteTime { Date().timeIntervalSinceReferenceDate }
