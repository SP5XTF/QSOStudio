import Foundation

// Zamienniki Combine (z prawdziwym powiadamianiem), AVFoundation, AppKit i klas programu dla całego AudioManager.
final class AnyCancellable {}
final class ObservableObjectPublisher {
    var handlers: [() -> Void] = []
    func send() { handlers.forEach { $0() } }
    func sink(_ handler: @escaping (()) -> Void) -> AnyCancellable { handlers.append { handler(()) }; return AnyCancellable() }
}
nonisolated(unsafe) var publishers: [ObjectIdentifier: ObservableObjectPublisher] = [:]
protocol ObservableObject: AnyObject {}
extension ObservableObject {
    var objectWillChange: ObservableObjectPublisher {
        if let p = publishers[ObjectIdentifier(self)] { return p }
        let p = ObservableObjectPublisher(); publishers[ObjectIdentifier(self)] = p; return p
    }
}
final class Subject<Value> {
    var value: Value
    var handlers: [(Value) -> Void] = []
    init(_ value: Value) { self.value = value }
    func removeDuplicates() -> Subject<Value> { self }
    func sink(_ handler: @escaping (Value) -> Void) -> AnyCancellable { handlers.append(handler); handler(value); return AnyCancellable() }
}
@propertyWrapper struct Published<Value> {
    private let subject: Subject<Value>
    init(wrappedValue: Value) { subject = Subject(wrappedValue) }
    @available(*, unavailable) var wrappedValue: Value { get { fatalError() } set { fatalError() } }
    var projectedValue: Subject<Value> { subject }
    static subscript<O: ObservableObject>(_enclosingInstance object: O, wrapped _: ReferenceWritableKeyPath<O, Value>,
                                          storage storage: ReferenceWritableKeyPath<O, Published<Value>>) -> Value {
        get { object[keyPath: storage].subject.value }
        set {
            object.objectWillChange.send()
            let subject = object[keyPath: storage].subject
            subject.handlers.forEach { $0(newValue) }          // jak w Combine: przed zapisaniem wartości
            subject.value = newValue
        }
    }
}

func L(_ key: String, _ args: Any...) -> String {
    args.enumerated().reduce(key) { $0.replacingOccurrences(of: "{\($1.offset + 1)}", with: "\($1.element)") }
}
typealias AudioDeviceID = UInt32
struct AudioDevice: Identifiable, Hashable, Sendable { let id: AudioDeviceID; let name: String; let uid: String }
enum AudioDevices {
    nonisolated(unsafe) static var ins: [AudioDevice] = []
    nonisolated(unsafe) static var outs: [AudioDevice] = []
    nonisolated(unsafe) static var handler: (@MainActor @Sendable ([AudioDevice], [AudioDevice]) -> Void)?
    static func all(input: Bool) -> [AudioDevice] { input ? ins : outs }
    static func onListChange(_ h: @escaping @MainActor @Sendable ([AudioDevice], [AudioDevice]) -> Void) { handler = h }
}
enum AudioError: LocalizedError {
    case noDevice, badFormat, superseded, notResponding
    var errorDescription: String? { "\(self)" }
}
final class AudioBridge: @unchecked Sendable {
    nonisolated(unsafe) static var last: [String: (AudioDeviceID, AudioDeviceID)] = [:]
    let label: String
    init(label: String) { self.label = label }
    var running = false, muted = false, radioTransmitting = false, appliesTXEqualizer = false
    var volume: Float = 0, inputChannel = 0, recoveryHold = 0.0, recoveryFade = 0.0, stuckStarts = 0
    var wantsStereo = false, startedStereo = false
    var needsStereoRestart: Bool { running && wantsStereo && !startedStereo }
    nonisolated(unsafe) static var starts = 0
    var secondsSinceInput: Double { running ? 0 : .infinity }
    let denoiser = AudioDenoiser()
    var onConfigurationChange: (() -> Void)?
    var onLevel: ((Float) -> Void)?
    var onSamples: (([Float], Double) -> Void)?
    @MainActor func start(inputID: AudioDeviceID, outputID: AudioDeviceID) async throws {
        running = false
        guard inputID != 0, outputID != 0 else { throw AudioError.noDevice }
        await Task.yield()
        Self.last[label] = (inputID, outputID); running = true; startedStereo = wantsStereo; Self.starts += 1
    }
    func stop() { running = false }
}
final class AudioDenoiser {
    enum Level: Int { case off = 0, light, medium, strong, maximum, ai, dx, nr4 }
    struct Config {
        var level: Level, voiceBand, agc, anf, snb, nb, apf: Bool, apfHz, apfBandwidth, aiStrength, nr4Strength: Double, eq: Bool, eqGains: [Double]
        var band: Bool, bandLow, bandHigh: Double, notches: [Double]
        var binaural: Bool, binauralPitch: Double, squelch: Bool, squelchSensitivity: Double
    }
    var squelchOpen: Bool? { nil }
    var config: Config?
    func setConfig(_ c: Config) { config = c }
}
enum TXEqualizer { static let bands = Array(0..<12), flat = [Double](repeating: 0, count: 12) }
final class TXEqualizerConfig { nonisolated(unsafe) static let shared = TXEqualizerConfig(); func set(enabled: Bool, gains: [Double]) {} }
@MainActor final class SpectrumModel {
    enum Role { case audio }
    init(role: Role) {}
    func ingest(db: [Float], sampleRate: Double) {}
}
final class SpectrumAnalyzer: @unchecked Sendable {
    init(fftSize: Int) {}
    var onSpectrum: (([Float], Double) -> Void)?
    func append(_ s: [Float], sampleRate: Double) {}
    func reset() {}
}
@MainActor final class SatelliteDoppler: ObservableObject { static let shared = SatelliteDoppler(); @Published var receivesOnSUB = false }
enum AppLog { static func info(_ m: String, _ t: String) {}; static func warn(_ m: String, _ t: String) {} }
final class NSWorkspace {
    nonisolated(unsafe) static let shared = NSWorkspace()
    let notificationCenter = NotificationCenter()
    static let willSleepNotification = Notification.Name("s"), screensDidWakeNotification = Notification.Name("w"), didWakeNotification = Notification.Name("d")
}
enum AVCaptureDevice {
    enum Status { case authorized, notDetermined, denied }
    enum Media { case audio }
    static func authorizationStatus(for: Media) -> Status { .authorized }
    static func requestAccess(for: Media) async -> Bool { true }
}
struct RigProfile: Identifiable { var id = UUID(); var name: String; var audioInUID: String?; var audioOutUID: String? }
@MainActor final class RigController: ObservableObject {
    @Published var profiles: [RigProfile] = []
    @Published var selectedID: UUID?
    @Published var modeCode = "1"
}
