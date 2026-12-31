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
    static func sampleRate(_ id: AudioDeviceID) -> Double { Fake.deviceRate }
    static func all(input: Bool) -> [AudioDevice] { [] }
}

enum Fake {
    nonisolated(unsafe) static var dead: Set<AudioDeviceID> = []
    nonisolated(unsafe) static var hangs = 0                 // tyle najbliższych odczytów inputNode nie wróci
    nonisolated(unsafe) static var release = false           // koniec zawieszenia
    nonisolated(unsafe) static var delay = 0.0
    nonisolated(unsafe) static var inputChannels: UInt32 = 1
    nonisolated(unsafe) static var playChannels: UInt32 = 0   // format ostatnio podłączonego odtwarzacza
    nonisolated(unsafe) static var binaural = false
    nonisolated(unsafe) static var tapRefusals = 0           // tyle najbliższych podłączeń odczytu kończy się wyjątkiem
    nonisolated(unsafe) static var deviceRate = 48000.0      // faktyczne próbkowanie; inny format odczytu - wyjątek
    nonisolated(unsafe) static var nodeRate = 48000.0        // format na wyjściu węzła, bywa z domyślnego wejścia Maca
    nonisolated(unsafe) static var engineRate = 48000.0      // format urządzenia według silnika
    nonisolated(unsafe) static var tapAttempts = 0
    nonisolated(unsafe) static var playRefusals = 0          // tyle najbliższych startów odtwarzacza kończy się wyjątkiem
    nonisolated(unsafe) static var rejectedBuffers = 0       // bufor w innym formacie niż odtwarzacz - w macOS wyjątek
    nonisolated(unsafe) static var captures: [AVAudioEngine] = []        // silniki, które ruszyły z odczytem próbek
    nonisolated(unsafe) static var mainThreadCalls = 0
    static func touch() { if Thread.isMainThread { mainThreadCalls += 1 } }
}

final class AVAudioFormat {
    let sampleRate: Double, channelCount: UInt32, isInterleaved = false
    init(channels: UInt32 = Fake.inputChannels, rate: Double = 48000) { channelCount = channels; sampleRate = rate }
    init?(standardFormatWithSampleRate: Double, channels: UInt32) { channelCount = channels; sampleRate = standardFormatWithSampleRate }
}
final class AVAudioPCMBuffer {
    let format: AVAudioFormat
    var frameLength: AVAudioFrameCount
    let floatChannelData: UnsafeMutablePointer<UnsafeMutablePointer<Float>>?
    init?(pcmFormat: AVAudioFormat, frameCapacity: AVAudioFrameCount) {
        format = pcmFormat; frameLength = frameCapacity
        floatChannelData = .allocate(capacity: Int(format.channelCount))
        for c in 0..<Int(format.channelCount) {
            floatChannelData![c] = .allocate(capacity: Int(frameCapacity))
            floatChannelData![c].initialize(repeating: 0.1 * Float(c + 1), count: Int(frameCapacity))
        }
    }
}
final class AVAudioPlayerNode {
    var scheduled = 0, format: AVAudioFormat?
    nonisolated(unsafe) static var last: AVAudioPCMBuffer?
    func play() { Fake.touch() }
    func stop() { Fake.touch() }
    func scheduleBuffer(_ buffer: AVAudioPCMBuffer, completionHandler: @escaping () -> Void) {
        if format?.channelCount != buffer.format.channelCount || format?.sampleRate != buffer.format.sampleRate { Fake.rejectedBuffers += 1 }
        scheduled += 1; Self.last = buffer; completionHandler() }
}
final class FakeUnit { var device: AudioDeviceID = 0; func setDeviceID(_ id: AudioDeviceID) throws { Fake.touch(); device = id } }
final class AVAudioInputNode {
    let auAudioUnit = FakeUnit()
    var tap: ((AVAudioPCMBuffer, Int) -> Void)?
    func outputFormat(forBus: Int) -> AVAudioFormat { AVAudioFormat(rate: Fake.nodeRate) }
    func inputFormat(forBus: Int) -> AVAudioFormat { AVAudioFormat(rate: Fake.engineRate) }
    func installTap(onBus: Int, bufferSize: AVAudioFrameCount, format: AVAudioFormat?, block: @escaping (AVAudioPCMBuffer, Int) -> Void) { tap = block }
    func removeTap(onBus: Int) { Fake.touch(); tap = nil }
}
final class FakeMixer { var outputVolume: Float = 1 }
struct FakeOutput { let auAudioUnit = FakeUnit() }
final class AVAudioEngine: NSObject {
    private let input = AVAudioInputNode()
    private var opened = false
    let outputNode = FakeOutput(), mainMixerNode = FakeMixer()
    private(set) var isRunning = false
    var inputNode: AVAudioInputNode {
        Fake.touch()
        if Fake.hangs > 0 {
            Fake.hangs -= 1
            while !Fake.release { usleep(5000) }
        }
        if Fake.delay > 0, !opened { usleep(UInt32(Fake.delay * 1_000_000)) }       // wejście powstaje przy pierwszym odczycie
        opened = true
        return input
    }
    var device: AudioDeviceID { input.auAudioUnit.device }
    var hasTap: Bool { input.tap != nil }
    func attach(_ node: AVAudioPlayerNode) {}
    var playChannels: UInt32 = 0
    func connect(_ node: AVAudioPlayerNode, to: FakeMixer, format: AVAudioFormat?) { node.format = format; playChannels = format!.channelCount; Fake.playChannels = playChannels }
    func prepare() {}
    func start() throws { Fake.touch(); isRunning = true; if hasTap { Fake.captures.append(self) } }
    func stop() { Fake.touch(); isRunning = false }
    func deliver(rate: Double = 48000) { input.tap?(AVAudioPCMBuffer(pcmFormat: AVAudioFormat(rate: rate), frameCapacity: 64)!, 0) }
}

// AudioGuard: wyjątek Objective-C jako błąd.
let QSOAudioExceptionDomain = "QSOStudio.AudioException"
typealias AVAudioChannelCount = UInt32
func QSOAudioSetInput(_ e: AVAudioEngine, _ id: AudioDeviceID) -> Error? { do { try e.inputNode.auAudioUnit.setDeviceID(id); return nil } catch { return error } }
func QSOAudioSetOutput(_ e: AVAudioEngine, _ id: AudioDeviceID) -> Error? { do { try e.outputNode.auAudioUnit.setDeviceID(id); return nil } catch { return error } }
func QSOAudioInstallTap(_ node: AVAudioInputNode, _ size: AVAudioFrameCount, _ format: AVAudioFormat?, _ block: @escaping (AVAudioPCMBuffer, Int) -> Void) -> Error? {
    Fake.tapAttempts += 1
    if Fake.tapRefusals > 0 || (format?.sampleRate ?? Fake.nodeRate) != Fake.deviceRate {
        Fake.tapRefusals = max(0, Fake.tapRefusals - 1)
        return NSError(domain: QSOAudioExceptionDomain, code: 1)
    }
    node.installTap(onBus: 0, bufferSize: size, format: format, block: block)
    return nil
}
func QSOAudioConnect(_ e: AVAudioEngine, _ p: AVAudioPlayerNode, _ f: AVAudioFormat) -> Error? { e.connect(p, to: e.mainMixerNode, format: f); return nil }
func QSOAudioStart(_ e: AVAudioEngine) -> Error? { e.prepare(); do { try e.start(); return nil } catch { return error } }
func QSOAudioPlay(_ p: AVAudioPlayerNode, _ when: Int?) -> Error? {
    if Fake.playRefusals > 0 { Fake.playRefusals -= 1; return NSError(domain: QSOAudioExceptionDomain, code: 1) }
    p.play(); return nil
}
extension Notification.Name { static let AVAudioEngineConfigurationChange = Notification.Name("AVAudioEngineConfigurationChange") }

final class AudioDenoiser {                                    // BIN: lewy 0,5, prawy 0,25
    private(set) var producedStereo = false
    func process(_ d: UnsafeMutablePointer<Float>, right: UnsafeMutablePointer<Float>?, count: Int, sampleRate: Double) -> Bool {
        producedStereo = Fake.binaural && right != nil
        guard Fake.binaural, let right else { return false }
        for i in 0..<count { d[i] = 0.5; right[i] = 0.25 }
        return true
    }
}
struct TXEqualizer { mutating func process(_ d: UnsafeMutablePointer<Float>, count: Int, gains: [Double], sampleRate: Double) {} }
final class TXEqualizerConfig: @unchecked Sendable { static let shared = TXEqualizerConfig(); let activeGains: [Double]? = nil }
@MainActor final class Levels { func update(rx: Float) {}; func update(tx: Float) {} }
final class Analyzer { func reset() {} }
typealias CFAbsoluteTime = Double
func CFAbsoluteTimeGetCurrent() -> CFAbsoluteTime { Date().timeIntervalSinceReferenceDate }
