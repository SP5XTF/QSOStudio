import Foundation

/// Zapisany obraz SSTV: podpis pod miniaturką z nazwy pliku „2026-12-29_211103UTC_ScottieS1_144.500MHz.png”.
struct SSTVGalleryItem: Equatable {
    /// Data i godzina UTC („2026-12-29 21:11”); plik nazwany inaczej - jego nazwa.
    let title: String
    /// Tryb i częstotliwość („ScottieS1 · 144.500 MHz”); pusty, gdy nazwa ich nie zawiera.
    let detail: String

    init(fileName: String) {
        let name = (fileName as NSString).deletingPathExtension
        let parts = name.components(separatedBy: "_")
        guard parts.count >= 2, Self.isDate(parts[0]), let time = Self.time(parts[1]) else {
            title = name
            detail = ""
            return
        }
        title = parts[0] + " " + time
        detail = parts.dropFirst(2)
            .map { $0.hasSuffix("MHz") ? String($0.dropLast(3)) + " MHz" : $0 }
            .joined(separator: " · ")
    }

    private static func isDate(_ text: String) -> Bool {
        let fields = text.components(separatedBy: "-")
        return fields.map(\.count) == [4, 2, 2] && fields.allSatisfy { $0.allSatisfy(\.isNumber) }
    }

    /// „211103UTC” -> „21:11”
    private static func time(_ text: String) -> String? {
        guard text.count == 9, text.hasSuffix("UTC"), text.prefix(6).allSatisfy(\.isNumber) else { return nil }
        return "\(text.prefix(2)):\(text.dropFirst(2).prefix(2))"
    }

    /// Obrazy PNG od najnowszego (nazwy zaczynają się od daty).
    static func newestFirst(_ files: [URL]) -> [URL] {
        files.filter { $0.pathExtension.lowercased() == "png" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
    }
}
