import Foundation

/// Element nakładany na nadawany obraz SSTV.
enum SSTVOverlayElement: String, CaseIterable, Identifiable {
    case thumbnail      // odpowiedź: miniaturka odebranego obrazu
    case report         // odpowiedź: znak korespondenta i raport
    case text           // własny tekst
    case call           // własny znak

    var id: String { rawValue }
}

/// Położenie, wielkość i kolor elementu. Położenie to ułamek wolnego miejsca (0 - lewy / górny brzeg, 1 - prawy / dolny),
/// więc element nigdy nie wychodzi poza obraz, także po zmianie tekstu, wielkości albo trybu SSTV.
struct SSTVOverlayStyle: Codable, Equatable {
    var x: Double
    var y: Double
    /// Napis: wysokość pisma jako część wysokości obrazu; miniaturka: szerokość jako część szerokości obrazu.
    var size: Double
    /// Kolor napisu albo ramki miniaturki, 0xRRGGBB.
    var color: Int

    /// Ciemny napis dostaje jasny cień, jasny - ciemny.
    var needsLightShadow: Bool {
        let r = Double((color >> 16) & 0xFF), g = Double((color >> 8) & 0xFF), b = Double(color & 0xFF)
        return 0.299 * r + 0.587 * g + 0.114 * b < 70
    }
}

/// Układ nakładki. Zwykły obraz i odpowiedź mają osobne układy.
struct SSTVOverlayLayout: Equatable {
    let isReply: Bool
    private var styles: [String: SSTVOverlayStyle] = [:]

    init(isReply: Bool, data: Data? = nil) {
        self.isReply = isReply
        if let data, let saved = try? JSONDecoder().decode([String: SSTVOverlayStyle].self, from: data) {
            for (key, style) in saved {
                guard let element = SSTVOverlayElement(rawValue: key) else { continue }
                self[element] = style
            }
        }
    }

    var data: Data? { try? JSONEncoder().encode(styles) }
    var isDefault: Bool { SSTVOverlayElement.allCases.allSatisfy { self[$0] == Self.standard($0, isReply: isReply) } }

    subscript(element: SSTVOverlayElement) -> SSTVOverlayStyle {
        get { styles[element.rawValue] ?? Self.standard(element, isReply: isReply) }
        set {
            var style = newValue
            let range = Self.sizeRange(element)
            style.x = min(max(style.x, 0), 1)
            style.y = min(max(style.y, 0), 1)
            style.size = min(max(style.size, range.lowerBound), range.upperBound)
            style.color &= 0xFFFFFF
            styles[element.rawValue] = style
        }
    }

    static func sizeRange(_ element: SSTVOverlayElement) -> ClosedRange<Double> {
        element == .thumbnail ? 0.15...0.6 : 0.05...0.35
    }

    static func standard(_ element: SSTVOverlayElement, isReply: Bool) -> SSTVOverlayStyle {
        switch element {
        case .thumbnail: return SSTVOverlayStyle(x: 0, y: 1, size: 0.30, color: 0xFFFFFF)
        case .report: return SSTVOverlayStyle(x: 0, y: 0, size: 0.15, color: 0xFF3B30)
        case .call: return isReply ? SSTVOverlayStyle(x: 1, y: 1, size: 0.15, color: 0xFFFFFF)
                                   : SSTVOverlayStyle(x: 0, y: 0, size: 1.0 / 7, color: 0xFFFFFF)
        case .text: return isReply ? SSTVOverlayStyle(x: 1, y: 0.74, size: 1.0 / 13, color: 0xFFFF00)
                                   : SSTVOverlayStyle(x: 0, y: 1, size: 1.0 / 13, color: 0xFFFF00)
        }
    }
}

/// Geometria nakładki; początek układu w lewym górnym rogu obrazu.
enum SSTVOverlayGeometry {
    /// Margines przy brzegu jako część szerokości i wysokości obrazu.
    static let margin = 0.03

    static func area(_ canvas: CGSize) -> CGRect {
        CGRect(x: canvas.width * margin, y: canvas.height * margin,
               width: canvas.width * (1 - 2 * margin), height: canvas.height * (1 - 2 * margin))
    }

    /// Mnożnik (najwyżej 1), przy którym element mieści się w obrazie.
    static func fit(_ size: CGSize, in canvas: CGSize) -> CGFloat {
        guard size.width > 0, size.height > 0 else { return 1 }
        let area = area(canvas)
        return min(1, area.width / size.width, area.height / size.height)
    }

    static func frame(_ size: CGSize, style: SSTVOverlayStyle, in canvas: CGSize) -> CGRect {
        let area = area(canvas)
        return CGRect(x: area.minX + max(area.width - size.width, 0) * style.x,
                      y: area.minY + max(area.height - size.height, 0) * style.y,
                      width: size.width, height: size.height)
    }

    /// Położenie elementu, którego lewy górny róg ma być w danym punkcie (przeciąganie myszą).
    static func position(origin: CGPoint, size: CGSize, in canvas: CGSize, current: SSTVOverlayStyle) -> (x: Double, y: Double) {
        let area = area(canvas)
        func fraction(_ value: CGFloat, _ free: CGFloat, _ old: Double) -> Double {
            free > 1 ? min(max(Double(value / free), 0), 1) : old
        }
        return (fraction(origin.x - area.minX, area.width - size.width, current.x),
                fraction(origin.y - area.minY, area.height - size.height, current.y))
    }

    /// Element pod punktem; napisy leżą na wierzchu, więc mają pierwszeństwo przed miniaturką.
    static func element(at point: CGPoint, frames: [SSTVOverlayElement: CGRect]) -> SSTVOverlayElement? {
        SSTVOverlayElement.allCases.reversed().first { frames[$0]?.contains(point) == true }
    }

    /// Obraz wpisany w pole podglądu z zachowaniem proporcji.
    static func aspectFit(_ size: CGSize, in box: CGSize) -> CGRect {
        guard size.width > 0, size.height > 0 else { return .zero }
        let scale = min(box.width / size.width, box.height / size.height)
        let w = size.width * scale, h = size.height * scale
        return CGRect(x: (box.width - w) / 2, y: (box.height - h) / 2, width: w, height: h)
    }

    /// Znak korespondenta i raport w dwóch wierszach.
    static func reportText(call: String, report: String) -> String {
        [call.uppercased(), report].map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: "\n")
    }
}
