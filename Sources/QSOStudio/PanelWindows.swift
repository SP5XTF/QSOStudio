import SwiftUI
import AppKit

// MARK: - Panele w osobnych oknach

/// Które panele otwierają się w osobnym oknie zamiast na dole okna głównego (jak Pomiar SWR czy „Jak mnie słychać”).
/// Domyślnie: spoty, bandmapa, alerty, propagacja i widmo audio - okna można ustawić obok albo na drugim monitorze.
/// Emisje (FT8, JS8, CW, RTTY, PSK, SSTV) i zawody zostają domyślnie na dole - pracuje się nimi razem z dziennikiem.
enum PanelPlacement {
    static let storageKey = "panel.detached"
    static let defaultDetached = "cluster,pota,bandmap,alerts,propagation,spectrum"

    static var detached: Set<String> {
        let raw = UserDefaults.standard.string(forKey: storageKey) ?? defaultDetached
        return Set(raw.split(separator: ",").map(String.init))
    }

    static func isDetached(_ item: SidebarItem) -> Bool { detached.contains(item.rawValue) }

    static func setDetached(_ item: SidebarItem, _ on: Bool) {
        var set = detached
        if on { set.insert(item.rawValue) } else { set.remove(item.rawValue) }
        let order = SidebarItem.allCases.map(\.rawValue)
        UserDefaults.standard.set(order.filter(set.contains).joined(separator: ","), forKey: storageKey)
    }
}

extension Notification.Name {
    /// Okno panelu „przypięte” z powrotem - okno główne pokazuje panel na dole (userInfo["panel"]).
    static let panelDocked = Notification.Name("qsostudio.panelDocked")
}

extension AppServices {
    /// Spot z klastra: znak do formularza, strojenie (z trybem, jeśli włączone „Ustaw tryb przy strojeniu”).
    @MainActor
    func tuneToSpot(_ spot: DXSpot) {
        logbook.prefill(spot.call)
        guard Bands.name(for: spot.frequencyHz) != nil else { return }
        let setsMode = UserDefaults.standard.object(forKey: "clusterSetsMode") as? Bool ?? true
        rig.tune(hz: spot.tuneHz, mode: setsMode ? spot.radioModeCode : nil)
    }
}

/// Zawartość panelu - ta sama na dole okna głównego i w osobnym oknie.
struct PanelContentView: View {
    let item: SidebarItem
    var inWindow = false
    @ObservedObject private var rig = AppServices.shared.rig
    @ObservedObject private var logbook = AppServices.shared.logbook
    private var services: AppServices { AppServices.shared }
    private var audio: AudioManager { services.audio }

    var body: some View {
        switch item {
        case .pota:
            POTAView(pota: services.pota, cat: rig)
        case .bandmap:
            BandmapView(rig: rig, cluster: services.cluster, pota: services.pota,
                        onClusterSpot: { spot in services.tuneToSpot(spot) },
                        onPOTASpot: { spot in services.pota.select(spot) })
        case .alerts:
            AlertListView(center: AlertCenter.shared)
        case .ft8:
            FT8View(ft8: services.ft8, audio: audio, cat: rig, txArmed: rig.txArmed, inWindow: inWindow)
        case .js8:
            JS8View(js8: services.js8, ft8: services.ft8, audio: audio, cat: rig)
        case .cw:
            CWView(cw: services.cw, audio: audio, cat: rig, txArmed: rig.txArmed)
        case .rtty:
            RTTYView(rtty: services.rtty, audio: audio, cat: rig, txArmed: rig.txArmed)
        case .psk:
            PSKView(psk: services.psk, audio: audio, cat: rig, txArmed: rig.txArmed)
        case .sstv:
            SSTVView(sstv: services.sstv, audio: audio, cat: rig, txArmed: rig.txArmed)
        case .kst:
            KSTChatPanel(chat: KSTChat.shared, logbook: services.logbook)
        case .dvk:
            VoiceKeyerPanel(keyer: VoiceKeyer.shared, audio: audio, cat: rig, txArmed: rig.txArmed)
        case .contest:
            ContestView(contest: services.contest, cat: rig, cluster: services.cluster)
        case .audio:
            ScrollView(.vertical) { AudioSettingsView(audio: audio).frame(maxWidth: .infinity, alignment: .topLeading) }
        case .spectrum:
            // widmo z wodospadem wypełnia panel - powiększenie panelu (okna) powiększa wodospad
            GeometryReader { geo in
                SpectrumView(model: audio.spectrum, audio: audio, filter: audio.listeningFilter, dialHz: rig.activeFreq,
                             modeCode: rig.modeCode, receiving: audio.listening,
                             totalHeight: max(180, geo.size.height - 110))
                    .onAppear { audio.setSpectrumNeeded(inWindow ? "spectrumWindow" : "audioTab", true) }
                    .onDisappear { audio.setSpectrumNeeded(inWindow ? "spectrumWindow" : "audioTab", false) }
            }
        case .rfscope:
            RFScopePanel(scope: RFScopeController.shared, rig: rig,
                         cluster: services.cluster, pota: services.pota,
                         onSpot: { spot in services.tuneToSpot(spot) },
                         onPOTA: { spot in services.pota.select(spot) },
                         listeningFilter: audio.listeningFilter)
        case .satellites:
            SatellitesPanel(tracker: SatelliteTracker.shared, logbook: services.logbook, rig: rig)
        case .qo100:
            QO100Panel(station: QO100Station.shared, rig: rig, audio: audio, cluster: services.cluster)
        case .repeaters:
            RepeatersPanel(rig: rig, logbook: services.logbook)
        case .rotator:
            RotatorPanel(rotator: RotatorController.shared)
        case .qslPrint:
            QSLPrintPanel(model: QSLPrintModel.shared, logbook: services.logbook)
        case .catlog:
            CATLogView(log: rig.logModel)
        case .propagation:
            PropagationView(service: PropagationService.shared, cluster: services.cluster,
                            myCall: logbook.myCall, myGrid: logbook.myGrid)
        default:
            DXClusterView(cluster: services.cluster, logbook: logbook,
                          currentBand: Bands.name(for: rig.activeFreq) ?? "",
                          canTune: true,                    // bez radia - częstotliwość do pracy ręcznej
                          onTune: { spot in services.tuneToSpot(spot) },
                          onSelect: { spot in logbook.prefill(spot.call) })
        }
    }
}

/// Osobne okno panelu: nagłówek z przyciskiem „Do okna głównego” i zawartość panelu.
struct PanelWindowView: View {
    let item: SidebarItem
    @State private var window: NSWindow?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: item.icon).foregroundStyle(Theme.accent)
                Text(item.title).font(.headline)
                Spacer()
                AlertBellButton()
                tabsMenu
                Button {
                    PanelPlacement.setDetached(item, false)
                    NotificationCenter.default.post(name: .panelDocked, object: nil, userInfo: ["panel": item.rawValue])
                    closeWindow()
                } label: {
                    Label(L("Do okna głównego"), systemImage: "rectangle.bottomhalf.inset.filled")
                }
                .help(L("Przypnij ten panel z powrotem na dole okna głównego"))
            }
            Divider()
            PanelContentView(item: item, inWindow: true)
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)
        }
        .padding(12)
        .frame(minWidth: 640, minHeight: 320)
        .background(WindowTitleSetter(title: item.title, key: "panel:" + item.rawValue, window: $window))
    }

    // MARK: Karty (ręcznie)

    private var tabsMenu: some View { WindowTabsMenu(window: window) }

    private func closeWindow() {
        DispatchQueue.main.async {
            NSApp.windows.first { $0.title == item.title && $0.isVisible && $0.isKeyWindow }?.close()
                ?? NSApp.keyWindow?.close()
        }
    }
}

/// Menu kart okna: dołącz to okno jako kartę do innego okna programu (panele, Pomiar SWR, „Jak mnie słychać”,
/// Dziennik, Radiostacje…) albo odłącz kartę z powrotem. Okna same się nie łączą.
struct WindowTabsMenu: View {
    let window: NSWindow?
    @State private var token = 0

    var body: some View {
        Menu {
            let others = PanelWindowRegistry.windows.filter { $0 !== window && $0.isVisible }
            if others.isEmpty {
                Text(L("Brak innych otwartych okien"))
            }
            ForEach(Array(others.enumerated()), id: \.offset) { _, other in
                Button(L("Dołącz jako kartę do: {1}", other.title)) {
                    guard let window else { return }
                    other.addTabbedWindow(window, ordered: .above)
                    window.makeKeyAndOrderFront(nil)
                    token += 1
                }
            }
            if others.count > 0 {
                Divider()
                Button(L("Zgrupuj wszystkie okna w karty")) { WindowLayouts.groupAll(); token += 1 }
            }
            if let window, (window.tabbedWindows?.count ?? 0) > 1 {
                Divider()
                Button(L("Odłącz tę kartę do osobnego okna")) {
                    window.moveTabToNewWindow(nil)
                    token += 1
                }
                Button(L("Rozdziel wszystkie karty na osobne okna")) { WindowLayouts.ungroupAll(); token += 1 }
            }
            if let window {
                Divider()
                Button((window.tabGroup?.isTabBarVisible ?? false) ? L("Ukryj pasek kart") : L("Pokaż pasek kart")) {
                    window.toggleTabBar(nil); token += 1
                }
            }
            Divider()
            Text(L("Okno można też przeciągnąć za kartę na pasek kart innego okna"))
        } label: {
            Image(systemName: "square.on.square")
        }
        .menuIndicator(.hidden)
        .fixedSize()
        .id(token)
        .help(L("Karty: dołącz to okno jako kartę do innego okna (panele, Pomiar SWR, Jak mnie słychać, Dziennik…) albo odłącz je z powrotem"))
    }
}

/// Okno narzędzia (Pomiar SWR, „Jak mnie słychać”, Dziennik, Radiostacje…) z menu kart na pasku okna -
/// można je dołączać jako karty do okien paneli i do siebie nawzajem.
struct TabbableWindow: ViewModifier {
    let title: String
    var id: String?
    @State private var window: NSWindow?

    func body(content: Content) -> some View {
        content
            .background(WindowTitleSetter(title: title, key: id, window: $window))
            .toolbar {
                ToolbarItem(placement: .primaryAction) { WindowTabsMenu(window: window) }
            }
    }
}

extension View {
    func tabbableWindow(_ title: String, id: String? = nil) -> some View { modifier(TabbableWindow(title: title, id: id)) }
}

/// Okna paneli otwarte w programie (do menu kart).
@MainActor
enum PanelWindowRegistry {
    private static var refs: [WeakWindow] = []
    private final class WeakWindow {
        weak var window: NSWindow?
        var key: String?
        init(_ w: NSWindow, key: String?) { window = w; self.key = key }
    }

    static var windows: [NSWindow] {
        refs.removeAll { $0.window == nil }
        return refs.compactMap(\.window)
    }

    static func register(_ window: NSWindow, key: String? = nil) {
        refs.removeAll { $0.window == nil }
        if let ref = refs.first(where: { $0.window === window }) {
            if let key { ref.key = key }
            return
        }
        refs.append(WeakWindow(window, key: key))
        WindowTabBarPreference.applyOnOpen(window)
    }

    /// Klucz okna do układów: "panel:ft8", "logbook", "heard"… (nil - okno spoza układów).
    static func key(of window: NSWindow) -> String? {
        if let key = refs.first(where: { $0.window === window })?.key { return key }
        guard let raw = window.identifier?.rawValue, !raw.isEmpty else { return nil }
        let id = raw.components(separatedBy: "-AppWindow").first ?? raw
        return WindowLayout.reopenableIDs.contains(id) ? id : nil
    }

    /// Otwarte okno o danym kluczu.
    static func window(forKey key: String) -> NSWindow? {
        windows.first { self.key(of: $0) == key }
    }
}

/// Ustawia tytuł okna NSWindow (WindowGroup z wartością ma domyślnie tytuł sceny), karty w trybie ręcznym
/// i przekazuje okno widokowi.
struct WindowTitleSetter: NSViewRepresentable {
    let title: String
    var key: String? = nil
    @Binding var window: NSWindow?

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { [weak view] in if let view { configure(view) } }
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        DispatchQueue.main.async { [weak view] in if let view { configure(view) } }
    }

    private func configure(_ view: NSView) {
        guard let win = view.window else { return }
        if win.title != title { win.title = title }
        if win.tabbingIdentifier != "qsostudio.panel" {
            win.tabbingIdentifier = "qsostudio.panel"
            // .automatic: macOS łączy okna w karty sam tylko przy ustawieniu systemowym „Preferuj karty: zawsze”
            // (domyślnie „w trybie pełnoekranowym”); poza tym - z menu kart w nagłówku okna
            win.tabbingMode = .automatic
            PanelWindowRegistry.register(win, key: key)
        }
        if window !== win { window = win }
    }
}

/// Konfiguracja → Program: które panele otwierają się w osobnym oknie.
struct PanelPlacementSettings: View {
    @AppStorage(PanelPlacement.storageKey) private var raw = PanelPlacement.defaultDetached

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L("Panele w osobnych oknach")).font(.headline)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), alignment: .leading)], alignment: .leading, spacing: 4) {
                ForEach(SidebarItem.allCases.filter(\.isPanel)) { item in
                    Toggle(isOn: Binding(get: { raw.split(separator: ",").contains(Substring(item.rawValue)) },
                                         set: { PanelPlacement.setDetached(item, $0); raw = UserDefaults.standard.string(forKey: PanelPlacement.storageKey) ?? "" })) {
                        Label(item.title, systemImage: item.icon)
                    }
                    .toggleStyle(.checkbox)
                }
            }
            Text(L("Zaznaczone panele wyskakują jako osobne okno (jak Pomiar SWR), niezaznaczone - na dole okna głównego. To samo zmienia przycisk w nagłówku panelu i menu prawego przycisku w pasku bocznym."))
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Bez poziomej kreski pod paskiem tytułu: macOS rysuje ją nad paskiem bocznym (i nad treścią), gdy lista
/// przewinie się pod pasek tytułu. Kreska jest ustawieniem okna i kolumn NavigationSplitView (NSSplitViewItem).
struct TitlebarSeparatorRemover: NSViewRepresentable {
    /// Ustawiane raz na okno (wcześniej przy każdym odświeżeniu widoku) - bez ciągłego grzebania w kolumnach
    /// NavigationSplitView, którymi zarządza SwiftUI.
    final class Coordinator { weak var window: NSWindow? }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        let coordinator = context.coordinator
        // SwiftUI tworzy kolumny z opóźnieniem - po chwili; widok i okno trzymane słabo
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak view] in
            guard let window = view?.window, coordinator.window !== window else { return }
            coordinator.window = window
            Self.apply(window)
        }
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {}

    static func apply(_ window: NSWindow) {
        if window.titlebarSeparatorStyle != .none { window.titlebarSeparatorStyle = .none }
        func visit(_ controller: NSViewController) {
            if let split = controller as? NSSplitViewController {
                for item in split.splitViewItems where item.titlebarSeparatorStyle != .none {
                    item.titlebarSeparatorStyle = .none
                }
            }
            controller.children.forEach(visit)
        }
        if let root = window.contentViewController { visit(root) }
    }
}

// MARK: - Dziennik i karta stacji w osobnych oknach

enum DetachedMain {
    static let logKey = "main.logDetached"
    static let cardKey = "main.cardDetached"

    /// Zamknięcie okna sceny o danym identyfikatorze (SwiftUI nadaje go oknu NSWindow).
    @MainActor
    static func closeWindow(id: String) {
        NSApp.windows.first { $0.identifier?.rawValue == id || $0.identifier?.rawValue.hasPrefix(id + "-") == true }?.close()
    }
}

/// Zamknięcie osobnego okna Dziennika / Karty stacji czerwonym przyciskiem = powrót do okna głównego
/// (wcześniej okno znikało, a w oknie głównym karta dalej była „odpięta” - nie było jej nigdzie do czasu restartu).
/// Przy zamykaniu programu nic nie zmienia - po starcie okno wraca na swoje miejsce.
struct DockOnCloseWatcher: NSViewRepresentable {
    let key: String

    final class Coordinator {
        var token: NSObjectProtocol?
        weak var window: NSWindow?
        deinit { if let token { NotificationCenter.default.removeObserver(token) } }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        let key = self.key
        DispatchQueue.main.async { [weak view] in
            guard let window = view?.window, context.coordinator.window !== window else { return }
            context.coordinator.window = window
            if let token = context.coordinator.token { NotificationCenter.default.removeObserver(token) }
            context.coordinator.token = NotificationCenter.default.addObserver(
                forName: NSWindow.willCloseNotification, object: window, queue: .main) { _ in
                    guard !DockOnCloseWatcher.terminating else { return }
                    UserDefaults.standard.set(false, forKey: key)
                }
        }
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {}

    /// Ustawiane przy zamykaniu programu (AppDelegate) - wtedy okna nie wracają do okna głównego.
    static var terminating = false
}

/// „Do okna głównego”: dziennik / karta wraca do okna głównego, osobne okno się zamyka.
struct DockBackButton: View {
    let key: String
    let windowID: String
    @AppStorage private var detached: Bool

    init(key: String, windowID: String) {
        self.key = key
        self.windowID = windowID
        _detached = AppStorage(wrappedValue: false, key)
    }

    var body: some View {
        if detached {
            Button {
                detached = false
                DetachedMain.closeWindow(id: windowID)
            } label: {
                Label(L("Do okna głównego"), systemImage: "rectangle.portrait.and.arrow.right")
            }
            .help(L("Wróć do okna głównego"))
        }
    }
}

/// Karta stacji (QRZ, zdjęcie, mapa) w osobnym oknie - ta sama stacja co w formularzu okna głównego.
struct StationCardWindowView: View {
    @ObservedObject var logbook: LogbookStore
    @ObservedObject var qrz: QRZClient
    @ObservedObject private var lookup = CallLookup.shared

    var body: some View {
        CallInfoCard(lookup: lookup, qrz: qrz, myGrid: logbook.myGrid, myCall: logbook.myCall)
            .padding(10)
            .frame(minWidth: 320, minHeight: 360)
            .toolbar { ToolbarItem(placement: .primaryAction) { DockBackButton(key: DetachedMain.cardKey, windowID: "stationcard") } }
            .background(DockOnCloseWatcher(key: DetachedMain.cardKey))
    }
}
