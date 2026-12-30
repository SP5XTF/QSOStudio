import SwiftUI
import AppKit
import ImageIO

/// Miniaturki zapisanych obrazów SSTV. Siatka wypełnia wolne miejsce, więc liczba widocznych obrazów zależy od
/// wielkości okna; starsze są po przewinięciu. Osobny widok, żeby zmiany tonu i postępu odbioru go nie odświeżały.
struct SSTVGalleryView: View {
    let files: [URL]
    /// Zwykła referencja bez obserwowania (z tego samego powodu).
    let sstv: SSTVManager

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 115), spacing: 8, alignment: .top)], spacing: 8) {
                ForEach(files, id: \.self) { SSTVThumbnailView(url: $0, sstv: sstv) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

private struct SSTVThumbnailView: View {
    let url: URL
    let sstv: SSTVManager
    @State private var image: CGImage?

    var body: some View {
        let item = SSTVGalleryItem(fileName: url.lastPathComponent)
        Button { NSWorkspace.shared.open(url) } label: {
            VStack(alignment: .leading, spacing: 2) {
                Color.black
                    .aspectRatio(5.0 / 4.0, contentMode: .fit)
                    .overlay {
                        if let shown = image ?? SSTVThumbnails.cached(url) {
                            Image(decorative: shown, scale: 1)
                                .resizable()
                                .interpolation(.medium)
                                .aspectRatio(contentMode: .fit)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                Text(verbatim: item.title)
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(item.detail.isEmpty ? item.title : "\(item.title) UTC · \(item.detail)")
        .accessibilityLabel(Text(verbatim: "\(item.title) \(item.detail)"))
        .contextMenu {
            Button(L("Odpowiedz z tą miniaturką")) { sstv.reply(toFile: url) }
            Button(L("Otwórz")) { NSWorkspace.shared.open(url) }
            Button(L("Pokaż w Finderze")) { NSWorkspace.shared.activateFileViewerSelecting([url]) }
        }
        .task(id: url) { image = await SSTVThumbnails.load(url) }
    }
}

/// Zmniejszone obrazy czytane poza głównym wątkiem i trzymane w pamięci podręcznej.
private enum SSTVThumbnails {
    private static let cache: NSCache<NSURL, CGImage> = {
        let cache = NSCache<NSURL, CGImage>()
        cache.countLimit = 400
        return cache
    }()

    static func cached(_ url: URL) -> CGImage? { cache.object(forKey: url as NSURL) }

    static func load(_ url: URL) async -> CGImage? {
        if let image = cached(url) { return image }
        return await Task.detached(priority: .utility) { () -> CGImage? in
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceThumbnailMaxPixelSize: 320        // ok. 125 pkt na ekranie Retina z zapasem
            ]
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
            cache.setObject(image, forKey: url as NSURL)
            return image
        }.value
    }
}
