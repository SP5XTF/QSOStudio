import Foundation

// Zamienniki AVFoundation: „urządzenie”, które można zatrzymać, i odtwarzacz liczący czas zegarem.
func L(_ key: String, _ args: Any...) -> String { key }
typealias AudioDeviceID = UInt32
typealias AVAudioFrameCount = UInt32

/// Sterowanie z testu.
enum Fake {
    static var engines: [AVAudioEngine] = []
    static var deviceMissing = false
    static var playRefusals = 0                  // start odtwarzacza kończy się wyjątkiem
    static var last: AVAudioEngine { engines.last! }
}

final class AVAudioFormat {
    let sampleRate: Double
    init?(standardFormatWithSampleRate rate: Double, channels: Int) { sampleRate = rate }
}
final class AVAudioPCMBuffer {
    var frameLength: AVAudioFrameCount = 0
    let floatChannelData: UnsafeMutablePointer<UnsafeMutablePointer<Float>>?
    init?(pcmFormat: AVAudioFormat, frameCapacity: AVAudioFrameCount) {
        floatChannelData = .allocate(capacity: 1)
        floatChannelData![0] = .allocate(capacity: Int(frameCapacity))
    }
}
struct AVAudioTime { var sampleTime: Int64; var isSampleTimeValid = true }
enum AVAudioPlayerNodeCompletionCallbackType { case dataPlayedBack }

final class AVAudioPlayerNode {
    var volume: Float = 1
    weak var engine: AVAudioEngine?
    var first: Float = -1                        // pierwsza próbka - skąd wznowiono
    var frames = 0
    var started: Double?
    var frozenAt: Double?                        // odtwarzacz stoi, choć silnik „działa”
    private var done: ((Int) -> Void)?
    var lastRenderTime: AVAudioTime? {
        guard engine?.isRunning == true, let started else { return nil }
        return AVAudioTime(sampleTime: Int64(((frozenAt ?? ProcessInfo.processInfo.systemUptime) - started) * 1000))
    }
    func playerTime(forNodeTime time: AVAudioTime) -> AVAudioTime? { time }
    func scheduleBuffer(_ buffer: AVAudioPCMBuffer, completionCallbackType: AVAudioPlayerNodeCompletionCallbackType,
                        completionHandler: @escaping (Int) -> Void) {
        first = buffer.floatChannelData![0][0]
        frames = Int(buffer.frameLength)
        done = completionHandler
    }
    func play() {
        started = ProcessInfo.processInfo.systemUptime
        DispatchQueue.main.asyncAfter(deadline: .now() + Double(frames) / 1000) { [weak self] in
            guard let self, self.engine?.isRunning == true, self.frozenAt == nil else { return }
            self.finish()
        }
    }
    func stop() { finish() }                     // jak w systemie: zatrzymanie też wywołuje zgłoszenie końca
    func finish() { let call = done; done = nil; call?(0) }
}

func QSOAudioPlay(_ p: AVAudioPlayerNode, _ when: AVAudioTime?) -> Error? {
    if Fake.playRefusals > 0 { Fake.playRefusals -= 1; return CocoaError(.featureUnsupported) }
    p.play(); return nil
}
struct FakeUnit { func setDeviceID(_ id: AudioDeviceID) throws { if Fake.deviceMissing { throw CocoaError(.fileNoSuchFile) } } }
struct FakeOutput { let auAudioUnit = FakeUnit() }
final class AVAudioEngine: NSObject {
    let outputNode = FakeOutput()
    let mainMixerNode = 0
    private(set) var isRunning = false
    var player: AVAudioPlayerNode?
    override init() { super.init(); Fake.engines.append(self) }
    func attach(_ node: AVAudioPlayerNode) { player = node; node.engine = self }
    func connect(_ node: AVAudioPlayerNode, to: Int, format: AVAudioFormat?) {}
    func prepare() {}
    func start() throws { isRunning = true }
    func stop() { isRunning = false }
    /// System zatrzymuje silnik przy zmianie urządzeń.
    func systemStop() { isRunning = false; NotificationCenter.default.post(name: .AVAudioEngineConfigurationChange, object: self) }
}
extension Notification.Name { static let AVAudioEngineConfigurationChange = Notification.Name("AVAudioEngineConfigurationChange") }

enum LogFrequency { static func band(for hz: Int) -> String? { [144: "2m", 145: "2m", 432: "70cm", 433: "70cm", 14: "20m", 7: "40m"][hz / 1_000_000] } }
