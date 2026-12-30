import SwiftUI
import AppKit

/// Podgląd nadawanego obrazu; napisy i miniaturkę przesuwa się myszą.
struct SSTVOverlayPreview: View {
    @ObservedObject var sstv: SSTVManager
    @State private var hovering = false
    @State private var drag: Drag?

    /// Chwycony element (nil - kliknięcie obok) i odległość kursora od jego lewego górnego rogu, w pikselach obrazu.
    private struct Drag {
        let element: SSTVOverlayElement?
        let grab: CGSize
    }

    var body: some View {
        GeometryReader { geo in
            let canvas = CGSize(width: sstv.txMode.width, height: sstv.txMode.height)
            let shown = SSTVOverlayGeometry.aspectFit(canvas, in: geo.size)
            let scale = shown.width / canvas.width
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 4).fill(Color.black)
                if let preview = sstv.txPreview {
                    Image(decorative: preview, scale: 1)
                        .resizable()
                        .interpolation(.medium)
                        .frame(width: shown.width, height: shown.height)
                        .offset(x: shown.minX, y: shown.minY)
                }
                if hovering || drag != nil {
                    ForEach(sstv.overlayElements) { element in
                        if let frame = sstv.overlayFrames[element] {
                            Rectangle()
                                .strokeBorder(drag?.element == element ? Theme.accent : Color.white.opacity(0.8),
                                              style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                                .frame(width: frame.width * scale, height: frame.height * scale)
                                .offset(x: shown.minX + frame.minX * scale, y: shown.minY + frame.minY * scale)
                        }
                    }
                }
            }
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard scale > 0 else { return }
                        func pixel(_ point: CGPoint) -> CGPoint {
                            CGPoint(x: (point.x - shown.minX) / scale, y: (point.y - shown.minY) / scale)
                        }
                        let active = drag ?? grab(at: pixel(value.startLocation))
                        if drag == nil { drag = active }
                        guard let element = active.element, value.translation != .zero else { return }
                        let point = pixel(value.location)
                        sstv.moveOverlay(element, to: CGPoint(x: point.x - active.grab.width, y: point.y - active.grab.height))
                    }
                    .onEnded { _ in drag = nil }
            )
        }
        .help(L("Przeciągnij napis albo miniaturkę, żeby zmienić położenie"))
    }

    private func grab(at point: CGPoint) -> Drag {
        guard let element = SSTVOverlayGeometry.element(at: point, frames: sstv.overlayFrames),
              let frame = sstv.overlayFrames[element] else { return Drag(element: nil, grab: .zero) }
        return Drag(element: element, grab: CGSize(width: point.x - frame.minX, height: point.y - frame.minY))
    }
}

/// Kolor i wielkość każdego widocznego napisu oraz miniaturki.
struct SSTVOverlayControls: View {
    @ObservedObject var sstv: SSTVManager

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L("NAPISY NA OBRAZIE")).font(.caption.bold()).foregroundStyle(Theme.header)
            ForEach(sstv.overlayElements) { element in
                HStack(spacing: 8) {
                    Text(Self.name(element)).font(.caption).frame(width: 130, alignment: .leading)
                    ColorPicker("", selection: color(element), supportsOpacity: false)
                        .labelsHidden()
                        .help(element == .thumbnail ? L("Kolor ramki") : L("Kolor napisu"))
                    Slider(value: size(element), in: SSTVOverlayLayout.sizeRange(element))
                        .frame(width: 130)
                        .help(L("Wielkość"))
                        .accessibilityLabel(Text(L("Wielkość")))
                }
            }
            HStack(spacing: 8) {
                Button(L("Przywróć układ")) { sstv.resetOverlay() }
                    .disabled(sstv.overlayLayout.isDefault)
                    .help(L("Domyślne położenie, wielkość i kolory"))
                Text(L("Przeciągnij napis na podglądzie, żeby go przesunąć."))
                    .font(.caption2).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .controlSize(.small)
    }

    private static func name(_ element: SSTVOverlayElement) -> String {
        switch element {
        case .call: return L("Mój znak")
        case .text: return L("Własny tekst")
        case .report: return L("Znak i raport")
        case .thumbnail: return L("Miniaturka")
        }
    }

    private func size(_ element: SSTVOverlayElement) -> Binding<Double> {
        Binding(get: { sstv.overlayLayout[element].size }, set: { sstv.overlayLayout[element].size = $0 })
    }

    private func color(_ element: SSTVOverlayElement) -> Binding<Color> {
        Binding(get: { Color(nsColor: sstv.overlayLayout[element].nsColor) },
                set: { sstv.overlayLayout[element].color = SSTVOverlayStyle.rgb(NSColor($0)) })
    }
}

extension SSTVOverlayStyle {
    var nsColor: NSColor {
        NSColor(srgbRed: CGFloat((color >> 16) & 0xFF) / 255, green: CGFloat((color >> 8) & 0xFF) / 255,
                blue: CGFloat(color & 0xFF) / 255, alpha: 1)
    }

    static func rgb(_ color: NSColor) -> Int {
        guard let c = color.usingColorSpace(.sRGB) else { return 0xFFFFFF }
        func byte(_ v: CGFloat) -> Int { Int((min(max(v, 0), 1) * 255).rounded()) }
        return byte(c.redComponent) << 16 | byte(c.greenComponent) << 8 | byte(c.blueComponent)
    }
}
