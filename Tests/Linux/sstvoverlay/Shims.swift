import Foundation

// Zamienniki Combine, AppKit, CoreGraphics i klas programu dla SSTVManager.
protocol ObservableObject: AnyObject {}
@propertyWrapper struct Published<Value> {
    var wrappedValue: Value
    init(wrappedValue: Value) { self.wrappedValue = wrappedValue }
}
func L(_ key: String, _ args: Any...) -> String { key }
enum AppLog { static func info(_ module: String, _ text: String) {} }

final class CATClient { var transmitting = false; var isConnected = true; func ptt(_ on: Bool) {} }
final class SampleTap { func set(_ name: String, _ tap: (([Float], Double) -> Void)?) {} }
final class AudioManager { let sampleTap = SampleTap() }
final class TXAudioPlayer { var level = 0.0; init(module: String) {}; func stop() {}; func check() {} }
final class SSTVDecoder {
    enum Event { case started(SSTVMode), progress(CGImage, Double), finished(CGImage, SSTVMode, Bool), tone(Float) }
    var onEvent: ((Event) -> Void)?
    func setPaused(_ paused: Bool) {}
    func stopReception() {}
    func append(_ samples: [Float], sampleRate: Double) {}
}

/// Zapis rysowania: co i gdzie trafiło na obraz (układ CoreGraphics, początek w lewym dolnym rogu).
enum Canvas {
    static var images: [(id: Int, rect: CGRect)] = []
    static var texts: [(text: String, rect: CGRect, font: CGFloat, color: NSColor)] = []
    static func reset() { images = []; texts = [] }
}
final class CGImage {
    let width: Int, height: Int, id: Int
    init(width: Int, height: Int, id: Int = 0) { self.width = width; self.height = height; self.id = id }
}
struct CGColorSpace {}
func CGColorSpaceCreateDeviceRGB() -> CGColorSpace { CGColorSpace() }
enum CGImageAlphaInfo: UInt32 { case noneSkipLast = 5 }
struct CGColor {}
final class CGContext {
    enum Quality { case high }
    let width: Int, height: Int
    var interpolationQuality = Quality.high
    let data: UnsafeMutableRawPointer?
    init?(data: UnsafeMutableRawPointer?, width: Int, height: Int, bitsPerComponent: Int, bytesPerRow: Int, space: CGColorSpace, bitmapInfo: UInt32) {
        self.width = width; self.height = height
        self.data = UnsafeMutableRawPointer.allocate(byteCount: bytesPerRow * height, alignment: 8)
        self.data?.initializeMemory(as: UInt8.self, repeating: 0, count: bytesPerRow * height)
    }
    deinit { data?.deallocate() }
    func setFillColor(gray: CGFloat, alpha: CGFloat) {}
    func setFillColor(_ color: CGColor) {}
    func fill(_ rect: CGRect) {}
    func draw(_ image: CGImage, in rect: CGRect) { Canvas.images.append((image.id, rect)) }
    func makeImage() -> CGImage? { CGImage(width: width, height: height, id: -1) }
}
final class NSGraphicsContext {
    static var current: NSGraphicsContext?
    init(cgContext: CGContext, flipped: Bool) {}
    static func saveGraphicsState() {}
    static func restoreGraphicsState() {}
}
struct NSColorSpace { static let sRGB = NSColorSpace() }
final class NSColor: Equatable {
    let redComponent: CGFloat, greenComponent: CGFloat, blueComponent: CGFloat
    init(srgbRed: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) { redComponent = srgbRed; greenComponent = green; blueComponent = blue }
    static let white = NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
    static let black = NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)
    var cgColor: CGColor { CGColor() }
    func usingColorSpace(_ space: NSColorSpace) -> NSColor? { self }
    static func == (a: NSColor, b: NSColor) -> Bool {
        a.redComponent == b.redComponent && a.greenComponent == b.greenComponent && a.blueComponent == b.blueComponent
    }
}
final class NSShadow { var shadowColor: NSColor?; var shadowBlurRadius: CGFloat = 0; var shadowOffset = NSSize.zero }
enum NSTextAlignment { case left, right, center }
final class NSMutableParagraphStyle { var alignment = NSTextAlignment.left }
final class NSFont {
    let size: CGFloat
    init(size: CGFloat) { self.size = size }
    static func boldSystemFont(ofSize size: CGFloat) -> NSFont { NSFont(size: size) }
}
extension NSAttributedString.Key {
    static let font = NSAttributedString.Key("font"), foregroundColor = NSAttributedString.Key("color")
    static let shadow = NSAttributedString.Key("shadow"), paragraphStyle = NSAttributedString.Key("paragraph")
}
struct NSStringDrawingOptions: OptionSet { let rawValue: Int; static let usesLineFragmentOrigin = NSStringDrawingOptions(rawValue: 1) }
extension NSAttributedString {
    private var fontSize: CGFloat { (attribute(.font, at: 0, effectiveRange: nil) as? NSFont)?.size ?? 0 }
    /// Przybliżenie pisma pogrubionego: 0,65 wysokości na znak, wiersz 1,2 wysokości.
    func size() -> CGSize {
        let lines = string.components(separatedBy: "\n")
        return CGSize(width: fontSize * 0.65 * CGFloat(lines.map(\.count).max() ?? 0), height: fontSize * 1.2 * CGFloat(lines.count))
    }
    func draw(with rect: CGRect, options: NSStringDrawingOptions) {
        Canvas.texts.append((string, rect, fontSize, attribute(.foregroundColor, at: 0, effectiveRange: nil) as! NSColor))
    }
}
let kCFNull = 0
func CGImageSourceCreateWithURL(_ url: URL, _ options: Int?) -> URL? { url.pathExtension == "png" ? url : nil }
func CGImageSourceCreateImageAtIndex(_ source: URL, _ index: Int, _ options: Int?) -> CGImage? { CGImage(width: 640, height: 496, id: 77) }
typealias CFURL = URL
