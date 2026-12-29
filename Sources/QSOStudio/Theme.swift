import SwiftUI

/// Ciemny motyw panelu radiowego.
enum Theme {
    static let background = Color(red: 0.035, green: 0.043, blue: 0.055)
    static let panel = Color(red: 0.075, green: 0.085, blue: 0.10)
    static let panelInner = Color(red: 0.05, green: 0.058, blue: 0.07)
    static let border = Color.white.opacity(0.08)
    static let accent = Color(red: 0.25, green: 0.62, blue: 1.0)
    static let header = Color(red: 1.0, green: 0.70, blue: 0.28)
    static let text = Color(white: 0.92)
    static let dim = Color(white: 0.52)
    static let tx = Color(red: 0.93, green: 0.27, blue: 0.24)
    static let ok = Color(red: 0.30, green: 0.80, blue: 0.45)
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
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(selected ? tint : Color.white.opacity(0.12)))
                .foregroundStyle(selected ? Color.white : Theme.text)
                .opacity(isEnabled ? 1 : 0.35)
                .contentShape(Rectangle())
        }

        private var background: Color {
            if selected { return tint.opacity(configuration.isPressed ? 0.5 : 0.32) }
            return Color.white.opacity(configuration.isPressed ? 0.16 : 0.06)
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
