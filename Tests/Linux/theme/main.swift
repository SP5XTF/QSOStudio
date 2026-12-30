import Foundation

// Motyw: zapisany wybór i czytelność kolorów (ThemePalette.swift, prawdziwy kod programu).
var passed = 0, failed = 0
func check(_ ok: Bool, _ name: String) {
    if ok { passed += 1 } else { failed += 1; print("  ✗ \(name)") }
}

check(AppTheme.saved(nil) == .dark, "bez wyboru - ciemny, jak przed aktualizacją")
check(AppTheme.saved("fioletowy") == .dark, "nieznana wartość - ciemny")
check(AppTheme.allCases.allSatisfy { AppTheme.saved($0.rawValue) == $0 }, "każdy wybór wraca po zapisaniu")

check(abs(ThemeRGB.white.contrast(with: ThemeRGB(0, 0, 0)) - 21) < 0.001, "biały na czarnym: 21")

// napisy na każdym tle: 4.5 (WCAG AA); czerwień nadawania w ciemnym motywie zostaje jak dotąd
for (name, p) in [("ciemny", ThemePalette.dark), ("jasny", ThemePalette.light)] {
    let texts = [("tekst", p.text), ("przygaszony", p.dim), ("akcent", p.accent), ("nagłówek", p.header), ("TX", p.tx), ("OK", p.ok)]
    let backs = [("tło", p.background), ("środek tła", p.backdropMiddle), ("koniec tła", p.backdropEnd), ("panel", p.panel), ("panel wewn.", p.panelInner)]
    for (t, color) in texts {
        for (b, back) in backs {
            let c = color.contrast(with: back)
            check(c >= 4.5, "\(name): \(t) na „\(b)” - kontrast \(String(format: "%.2f", c))")
        }
    }
}

// plakietki z czarnym napisem mają stałe tło z motywu ciemnego
let black = ThemeRGB(0, 0, 0)
for (name, c) in [("OK", ThemePalette.dark.ok), ("nagłówek", ThemePalette.dark.header), ("akcent", ThemePalette.dark.accent)] {
    check(c.contrast(with: black) >= 4.5, "czarny napis na plakietce \(name)")
}

// kolory pasm i emisji: przyciemnione są czytelne na jasnym tle i zachowują odcień
let samples: [(String, ThemeRGB)] = [("żółty", ThemeRGB(1, 0.8, 0)), ("miętowy", ThemeRGB(0, 0.78, 0.75)), ("biały", .white),
                                     ("pomarańczowy", ThemeRGB(1, 0.58, 0)), ("zielony", ThemeRGB(0.16, 0.80, 0.25)),
                                     ("23 cm", ThemeRGB(0.75, 0.55, 1.0)), ("beacon", ThemeRGB(0.95, 0.85, 0.25))]
for (name, color) in samples {
    let r = color.readableOnLight()
    check(r.contrast(with: ThemePalette.light.background) >= 4.5, "\(name) czytelny na jasnym tle")
    check(abs(r.r * color.g - r.g * color.r) < 0.001 && abs(r.g * color.b - r.b * color.g) < 0.001, "\(name): ten sam odcień")
}
let dark = ThemeRGB(0.1, 0.1, 0.4)
check(dark.readableOnLight() == dark, "ciemny kolor zostaje bez zmian")

print("  \(passed) OK, \(failed) błędów")
exit(failed == 0 ? 0 : 1)
