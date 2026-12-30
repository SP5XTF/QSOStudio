import Foundation

/// Motyw okien programu. Domyślnie ciemny - program był taki od początku, więc aktualizacja niczego nie zmienia.
enum AppTheme: String, CaseIterable, Identifiable {
    case system, light, dark

    static let storageKey = "appTheme"

    var id: String { rawValue }

    static func saved(_ raw: String?) -> AppTheme { raw.flatMap(AppTheme.init(rawValue:)) ?? .dark }
    static var current: AppTheme { saved(UserDefaults.standard.string(forKey: storageKey)) }
}

/// Składowe koloru sRGB (0…1) i kontrast według WCAG - bez AppKit, żeby dało się to sprawdzić na Linuksie.
struct ThemeRGB: Equatable {
    var r: Double, g: Double, b: Double

    init(_ r: Double, _ g: Double, _ b: Double) { self.r = r; self.g = g; self.b = b }

    static let white = ThemeRGB(1, 1, 1)

    var luminance: Double {
        func linear(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }

    func contrast(with other: ThemeRGB) -> Double {
        let a = luminance, b = other.luminance
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    /// Ten sam odcień przyciemniony tak, żeby napis był czytelny na jasnym panelu (żółty, miętowy, biały…).
    /// Kolor, który już jest dość ciemny, zostaje bez zmian.
    func readableOnLight(minimum: Double = 4.5, background: ThemeRGB = ThemePalette.light.background) -> ThemeRGB {
        var factor = 1.0
        var result = self
        while result.contrast(with: background) < minimum, factor > 0 {
            factor -= 0.02
            result = ThemeRGB(r * factor, g * factor, b * factor)
        }
        return result
    }
}

/// Kolory motywu: ciemny (jak dotąd) i jasny.
struct ThemePalette {
    let background, backdropMiddle, backdropEnd, panel, panelInner: ThemeRGB
    let accent, header, text, dim, tx, ok: ThemeRGB

    static let dark = ThemePalette(
        background: ThemeRGB(0.035, 0.043, 0.055), backdropMiddle: ThemeRGB(0.06, 0.08, 0.12),
        backdropEnd: ThemeRGB(0.04, 0.05, 0.07), panel: ThemeRGB(0.075, 0.085, 0.10),
        panelInner: ThemeRGB(0.05, 0.058, 0.07),
        accent: ThemeRGB(0.25, 0.62, 1.0), header: ThemeRGB(1.0, 0.70, 0.28), text: ThemeRGB(0.92, 0.92, 0.92),
        dim: ThemeRGB(0.52, 0.52, 0.52), tx: ThemeRGB(0.93, 0.27, 0.24), ok: ThemeRGB(0.30, 0.80, 0.45))

    static let light = ThemePalette(
        background: ThemeRGB(0.93, 0.94, 0.96), backdropMiddle: ThemeRGB(0.89, 0.92, 0.97),
        backdropEnd: ThemeRGB(0.92, 0.93, 0.95), panel: ThemeRGB(1, 1, 1),
        panelInner: ThemeRGB(0.965, 0.97, 0.98),
        accent: ThemeRGB(0.0, 0.38, 0.80), header: ThemeRGB(0.60, 0.33, 0.0), text: ThemeRGB(0.11, 0.12, 0.14),
        dim: ThemeRGB(0.40, 0.41, 0.43), tx: ThemeRGB(0.78, 0.13, 0.11), ok: ThemeRGB(0.05, 0.45, 0.20))
}
