import SwiftUI
import AppKit

extension AppTheme {
    var name: String {
        switch self {
        case .system: return L("Jak w systemie")
        case .light: return L("Jasny")
        case .dark: return L("Ciemny")
        }
    }

    /// Ustawia wygląd całego programu: wszystkie okna, arkusze, menu i komunikaty zmieniają się od razu.
    @MainActor
    func apply() {
        switch self {
        case .system: NSApplication.shared.appearance = nil
        case .light: NSApplication.shared.appearance = NSAppearance(named: .aqua)
        case .dark: NSApplication.shared.appearance = NSAppearance(named: .darkAqua)
        }
    }
}

/// Kolory programu; każdy ma odmianę jasną i ciemną i sam zmienia się z motywem.
enum Theme {
    static let background = dynamic(\.background)
    static let backdropMiddle = dynamic(\.backdropMiddle)
    static let backdropEnd = dynamic(\.backdropEnd)
    static let panel = dynamic(\.panel)
    static let panelInner = dynamic(\.panelInner)
    static let accent = dynamic(\.accent)
    static let header = dynamic(\.header)
    static let text = dynamic(\.text)
    static let dim = dynamic(\.dim)
    static let tx = dynamic(\.tx)
    static let ok = dynamic(\.ok)
    static let border = ink.opacity(0.08)

    /// Linie, ramki i delikatne tła (z `.opacity`): białe w motywie ciemnym, czarne w jasnym.
    static let ink = dynamic(dark: .white, light: .black)
    /// Zagłębione tło list i pól (z `.opacity`): w motywie jasnym dużo słabsze, żeby nie było szare.
    static let well = dynamic(dark: .black, light: NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.18))
    /// Cień kart.
    static let shadow = dynamic(dark: NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.25),
                                light: NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.10))
    /// Napis na zaznaczonym przycisku (tło to rozjaśniony kolor akcentu).
    static let selectedText = dynamic(dark: .white, light: color(ThemePalette.light.text))

    // Kolory systemowe na napisy i małe znaczniki - w motywie jasnym przyciemnione do czytelnych.
    static let warn = readable(.orange)
    static let green = readable(.green)
    static let yellow = readable(.yellow)
    static let teal = readable(.teal)

    // Tła plakietek z czarnym napisem - takie same w obu motywach.
    static let accentFill = Color(nsColor: color(ThemePalette.dark.accent))
    static let headerFill = Color(nsColor: color(ThemePalette.dark.header))
    static let okFill = Color(nsColor: color(ThemePalette.dark.ok))

    private static func color(_ c: ThemeRGB) -> NSColor { NSColor(srgbRed: c.r, green: c.g, blue: c.b, alpha: 1) }

    private static func isDark(_ appearance: NSAppearance) -> Bool {
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
    }

    private static func dynamic(_ part: KeyPath<ThemePalette, ThemeRGB>) -> Color {
        dynamic(dark: color(ThemePalette.dark[keyPath: part]), light: color(ThemePalette.light[keyPath: part]))
    }

    private static func dynamic(dark: NSColor, light: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { isDark($0) ? dark : light })
    }

    /// Dowolny kolor jako kolor napisu: w motywie ciemnym bez zmian, w jasnym przyciemniony do czytelnego.
    /// Wywoływać raz i trzymać w stałej - każde wywołanie tworzy nowy obiekt koloru.
    static func readable(_ source: Color) -> Color {
        let base = NSColor(source)
        return Color(nsColor: NSColor(name: nil) { appearance in
            var result = base
            appearance.performAsCurrentDrawingAppearance {
                guard let c = base.usingColorSpace(.sRGB) else { return }
                result = c
                guard !isDark(appearance) else { return }
                result = color(ThemeRGB(Double(c.redComponent), Double(c.greenComponent), Double(c.blueComponent)).readableOnLight())
            }
            return result
        })
    }
}

extension View {
    /// Obszar zawsze ciemny, niezależnie od motywu: skop, wodospady, mapy, podgląd obrazów. Napisy i kolory
    /// na nim też są wtedy z motywu ciemnego.
    func darkSurface() -> some View { environment(\.colorScheme, .dark) }
}

/// Panel z nagłówkiem w kolorze akcentu.
/// Zwinięte ramki kolumn okna głównego (klucze stałe - tytuły zmieniają się z językiem); zapamiętywane.
@MainActor
final class PanelCollapse: ObservableObject {
    static let shared = PanelCollapse()
    @Published private(set) var collapsed: Set<String>

    init() { collapsed = Set(UserDefaults.standard.stringArray(forKey: "layout.collapsedPanels") ?? []) }

    func toggle(_ key: String) {
        if collapsed.contains(key) { collapsed.remove(key) } else { collapsed.insert(key) }
        UserDefaults.standard.set(collapsed.sorted(), forKey: "layout.collapsedPanels")
    }
}

struct RigPanel<Content: View>: View {
    let title: String?
    var trailing: String? = nil
    /// Klucz zwijania (kolumny okna głównego): kliknięcie tytułu zwija ramkę do jednego wiersza. nil - bez zwijania.
    var collapseKey: String? = nil
    @ViewBuilder var content: Content
    @ObservedObject private var collapse = PanelCollapse.shared

    private var isCollapsed: Bool { collapseKey.map { collapse.collapsed.contains($0) } ?? false }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let title {
                HStack(spacing: 4) {
                    if collapseKey != nil {
                        Image(systemName: isCollapsed ? "chevron.right" : "chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(Theme.dim)
                            .frame(width: 10)
                    }
                    Text(title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.header)
                    Spacer()
                    if let trailing {
                        Text(trailing).font(.system(size: 11, design: .monospaced)).foregroundStyle(Theme.dim)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture { if let collapseKey { collapse.toggle(collapseKey) } }
                .help(collapseKey != nil ? L("Kliknij, żeby zwinąć albo rozwinąć") : "")
            }
            if !isCollapsed { content }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.border))
    }
}

/// Przycisk panelu: zaznaczony = podświetlona ramka i tło w kolorze akcentu.
struct RigButtonStyle: ButtonStyle {
    var selected = false
    var tint: Color = Theme.accent
    var height: CGFloat = 24
    var fontSize: CGFloat = 12

    func makeBody(configuration: Configuration) -> some View {
        RigButtonBody(configuration: configuration, selected: selected, tint: tint, height: height, fontSize: fontSize)
    }

    private struct RigButtonBody: View {
        let configuration: Configuration
        let selected: Bool
        let tint: Color
        let height: CGFloat
        let fontSize: CGFloat
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .font(.system(size: fontSize, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, minHeight: height)
                .padding(.horizontal, 4)
                .background(background, in: RoundedRectangle(cornerRadius: 5))
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(selected ? tint : Theme.ink.opacity(0.12)))
                .foregroundStyle(selected ? Theme.selectedText : Theme.text)
                .opacity(isEnabled ? 1 : 0.35)
                .contentShape(Rectangle())
        }

        private var background: Color {
            if selected { return tint.opacity(configuration.isPressed ? 0.5 : 0.32) }
            return Theme.ink.opacity(configuration.isPressed ? 0.16 : 0.06)
        }
    }
}

/// Układ „płynący”: elementy w wierszu, a gdy brakuje miejsca - w kolejnym (jak tekst).
struct FlowLayout: Layout {
    var spacing: CGFloat = 5

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {                     // nowy wiersz
                y += rowHeight + spacing
                x = 0
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: proposal.width ?? widest, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                y += rowHeight + spacing
                x = bounds.minX
                rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
