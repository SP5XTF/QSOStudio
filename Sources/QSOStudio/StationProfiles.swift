import SwiftUI
import AppKit

// MARK: - Profile stacji

/// Profil stacji: znak, lokator, QTH i pola MY_* zapisywane w każdej łączności. Kilka profili - np. dom,
/// działka, wyjazd /P, aktywacja parku POTA, znak okolicznościowy. Aktywny profil wypełnia „Mój znak”,
/// „Mój lokator” i pola profilu w dzienniku.
struct StationProfile: Codable, Identifiable, Hashable {
    var id = UUID()
    var label: String
    var call = ""
    var grid = ""
    var operatorName = ""
    var qth = ""
    var country = ""
    var dxcc = ""
    var cqZone = ""
    var ituZone = ""
    var potaRef = ""            // MY_POTA_REF (aktywacja parku)
    var sotaRef = ""            // MY_SOTA_REF
    var wwffRef = ""            // MY_WWFF_REF
    var iota = ""               // MY_IOTA
    var rig = ""                // MY_RIG
    var antenna = ""            // MY_ANTENNA

    /// Dodatkowe pola ADIF (poza tymi, które dziennik trzyma sam: MY_NAME, MY_CITY…).
    var extraADIF: [String: String] {
        var fields = ["MY_POTA_REF": potaRef.uppercased(), "MY_SOTA_REF": sotaRef.uppercased(),
                      "MY_WWFF_REF": wwffRef.uppercased(), "MY_IOTA": iota.uppercased(),
                      "MY_RIG": rig, "MY_ANTENNA": antenna]
        if !potaRef.isEmpty {
            fields["MY_SIG"] = "POTA"
            fields["MY_SIG_INFO"] = potaRef.uppercased()
        }
        return fields.filter { !$0.value.trimmingCharacters(in: .whitespaces).isEmpty }
    }
}

/// Aktywność: jednym kliknięciem przełącza profil stacji, radio i panel na dole okna
/// (np. „Zawody z domu” - profil Dom, FTDX101, panel Zawody; „POTA /P” - profil parku, IC-705, panel POTA).
struct StationActivity: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var profileID: UUID?
    var rigID: UUID?
    var panel: String?          // SidebarItem.rawValue; nil - bez zmiany panelu
    var connectRig = true
}

extension Notification.Name {
    /// Aktywność włączona - MainView pokazuje jej panel (userInfo["panel"]).
    static let activityActivated = Notification.Name("qsostudio.activityActivated")
}

@MainActor
final class StationProfileStore: ObservableObject {
    static let shared = StationProfileStore()

    @Published private(set) var profiles: [StationProfile] = [] { didSet { save() } }
    @Published private(set) var activities: [StationActivity] = [] { didSet { save() } }
    @Published private(set) var activeID: UUID? {
        didSet { UserDefaults.standard.set(activeID?.uuidString, forKey: Self.activeKey) }
    }
    @Published private(set) var activeActivityID: UUID?

    private static let profilesKey = "stationProfiles"
    private static let activitiesKey = "stationActivities"
    private static let activeKey = "stationProfileActive"
    private var loading = true

    var active: StationProfile? { profiles.first { $0.id == activeID } }

    private init() {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: Self.profilesKey),
           let list = try? JSONDecoder().decode([StationProfile].self, from: data) {
            profiles = list
        }
        if let data = defaults.data(forKey: Self.activitiesKey),
           let list = try? JSONDecoder().decode([StationActivity].self, from: data) {
            activities = list
        }
        let saved = defaults.string(forKey: Self.activeKey).flatMap(UUID.init)
        activeID = profiles.contains { $0.id == saved } ? saved : profiles.first?.id
        loading = false
    }

    private func save() {
        guard !loading else { return }
        let defaults = UserDefaults.standard
        if let data = try? JSONEncoder().encode(profiles) { defaults.set(data, forKey: Self.profilesKey) }
        if let data = try? JSONEncoder().encode(activities) { defaults.set(data, forKey: Self.activitiesKey) }
    }

    /// Pierwsze użycie: profil „Dom” z danych, które już są w dzienniku (okno Profil stacji ze starszych wersji).
    func ensureDefault(from logbook: LogbookStore) {
        guard profiles.isEmpty else { return }
        var profile = StationProfile(label: L("Dom"))
        profile.capture(from: logbook)
        profiles = [profile]
        activeID = profile.id
    }

    // MARK: Profile

    /// Przełącza aktywny profil i przepisuje go do dziennika.
    func activate(_ id: UUID, logbook: LogbookStore) {
        guard let profile = profiles.first(where: { $0.id == id }) else { return }
        activeID = id
        profile.apply(to: logbook)
    }

    /// Okno Profil stacji zapisało dane - trafiają do aktywnego profilu.
    func updateActive(_ change: (inout StationProfile) -> Void) {
        guard let index = profiles.firstIndex(where: { $0.id == activeID }) else { return }
        change(&profiles[index])
    }

    @discardableResult
    func addProfile(copying source: StationProfile?, label: String) -> StationProfile {
        var profile = source ?? StationProfile(label: label)
        profile.id = UUID()
        profile.label = label
        profiles.append(profile)
        return profile
    }

    func rename(_ id: UUID, to label: String) {
        guard let index = profiles.firstIndex(where: { $0.id == id }), !label.isEmpty else { return }
        profiles[index].label = label
    }

    func deleteProfile(_ id: UUID, logbook: LogbookStore) {
        guard profiles.count > 1 else { return }                     // zawsze zostaje jeden profil
        profiles.removeAll { $0.id == id }
        for index in activities.indices where activities[index].profileID == id { activities[index].profileID = nil }
        if activeID == id, let first = profiles.first { activate(first.id, logbook: logbook) }
    }

    // MARK: Aktywności

    func saveActivity(_ activity: StationActivity) {
        if let index = activities.firstIndex(where: { $0.id == activity.id }) {
            activities[index] = activity
        } else {
            activities.append(activity)
        }
    }

    func deleteActivity(_ id: UUID) {
        activities.removeAll { $0.id == id }
        if activeActivityID == id { activeActivityID = nil }
    }

    /// Włącza aktywność: profil stacji, radio (z połączeniem) i panel.
    func start(_ activity: StationActivity, logbook: LogbookStore, rig: RigController) {
        activeActivityID = activity.id
        if let profileID = activity.profileID { activate(profileID, logbook: logbook) }
        if let rigID = activity.rigID, rig.profiles.contains(where: { $0.id == rigID }) {
            rig.select(rigID)
            if activity.connectRig && !rig.isConnected { rig.connect() }
        }
        if let panel = activity.panel {
            NotificationCenter.default.post(name: .activityActivated, object: nil, userInfo: ["panel": panel])
        }
    }
}

extension StationProfile {
    @MainActor
    mutating func capture(from logbook: LogbookStore) {
        call = logbook.myCall
        grid = logbook.myGrid
        operatorName = logbook.myName
        qth = logbook.myQTH
        country = logbook.myCountry
        dxcc = logbook.myDXCC
        cqZone = logbook.myCQZone
        ituZone = logbook.myITUZone
    }

    @MainActor
    func apply(to logbook: LogbookStore) {
        logbook.myCall = call
        logbook.myGrid = grid
        logbook.myName = operatorName
        logbook.myQTH = qth
        logbook.myCountry = country
        logbook.myDXCC = dxcc
        logbook.myCQZone = cqZone
        logbook.myITUZone = ituZone
    }
}

// MARK: - Menu na pasku narzędzi

/// Przycisk na pasku narzędzi: aktywny profil stacji, szybkie przełączanie profili i aktywności.
struct StationProfileMenu: View {
    @ObservedObject var store: StationProfileStore
    @ObservedObject var logbook: LogbookStore
    @ObservedObject var rig: RigController
    @Binding var showEditor: Bool
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Menu {
            Section(L("Profil stacji")) {
                ForEach(store.profiles) { profile in
                    Button {
                        store.activate(profile.id, logbook: logbook)
                    } label: {
                        if profile.id == store.activeID {
                            Label(profile.label + "  " + profile.call, systemImage: "checkmark")
                        } else {
                            Text(profile.label + "  " + profile.call)
                        }
                    }
                }
            }
            if !store.activities.isEmpty {
                Section(L("Aktywności")) {
                    ForEach(store.activities) { activity in
                        Button {
                            store.start(activity, logbook: logbook, rig: rig)
                        } label: {
                            if activity.id == store.activeActivityID {
                                Label(activity.name, systemImage: "checkmark")
                            } else {
                                Text(activity.name)
                            }
                        }
                    }
                }
            }
            Divider()
            Button(L("Edytuj profil stacji…")) { openWindow(id: "profile") }
            Button(L("Profile i aktywności…")) { showEditor = true }
        } label: {
            Label(store.active.map { $0.label + " · " + $0.call } ?? L("Profil"), systemImage: "person.crop.square")
                .labelStyle(.titleAndIcon)
        }
        .help(L("Profil stacji i aktywności: znak, lokator, QTH, radio i panel jednym kliknięciem"))
        .onAppear { store.ensureDefault(from: logbook) }
    }
}

// MARK: - Edytor profili i aktywności

struct StationProfilesEditor: View {
    @ObservedObject var store: StationProfileStore
    @ObservedObject var logbook: LogbookStore
    @ObservedObject var rig: RigController
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openWindow) private var openWindow

    @State private var newProfileName = ""
    @State private var renaming: UUID?
    @State private var renameText = ""
    @State private var editingActivity: StationActivity?

    /// Panele, które aktywność może pokazać.
    private static let panels: [SidebarItem] = SidebarItem.allCases.filter { $0.isPanel }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L("Profile stacji i aktywności")).font(.title2.bold())
            HStack(alignment: .top, spacing: 18) {
                profilesBox
                activitiesBox
            }
            HStack {
                Text(L("Profil przechowuje znak, lokator, QTH i pola MY_* (POTA, SOTA, WWFF, IOTA, radio, antena). Dane aktywnego profilu edytuje okno Profil stacji."))
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                Button(L("Gotowe")) { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 820, height: 480)
        .sheet(item: $editingActivity) { activity in
            ActivityForm(activity: activity, profiles: store.profiles, rigs: rig.profiles, panels: Self.panels) { saved in
                store.saveActivity(saved)
            }
        }
    }

    private var profilesBox: some View {
        GroupBox(L("Profile stacji")) {
            VStack(alignment: .leading, spacing: 6) {
                List {
                    ForEach(store.profiles) { profile in
                        HStack {
                            Image(systemName: profile.id == store.activeID ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(profile.id == store.activeID ? Theme.ok : .secondary)
                                .onTapGesture { store.activate(profile.id, logbook: logbook) }
                            if renaming == profile.id {
                                TextField("", text: $renameText, onCommit: {
                                    store.rename(profile.id, to: renameText.trimmingCharacters(in: .whitespaces))
                                    renaming = nil
                                })
                            } else {
                                Text(profile.label).bold()
                                Text(profile.call).font(.system(.body, design: .monospaced))
                                Text(profile.grid).foregroundStyle(.secondary)
                                if !profile.potaRef.isEmpty {
                                    Text(profile.potaRef).font(.caption).foregroundStyle(Theme.ok)
                                }
                            }
                            Spacer()
                            Menu {
                                Button(L("Ustaw jako aktywny")) { store.activate(profile.id, logbook: logbook) }
                                Button(L("Zmień nazwę")) { renaming = profile.id; renameText = profile.label }
                                Button(L("Duplikuj")) { _ = store.addProfile(copying: profile, label: profile.label + " 2") }
                                Divider()
                                Button(L("Usuń"), role: .destructive) { store.deleteProfile(profile.id, logbook: logbook) }
                                    .disabled(store.profiles.count < 2)
                            } label: { Image(systemName: "ellipsis.circle") }
                            .menuStyle(.borderlessButton)
                            .frame(width: 30)
                        }
                    }
                }
                .frame(minHeight: 260)
                HStack {
                    TextField(L("Nazwa nowego profilu (np. Działka, /P, SN0…)"), text: $newProfileName)
                    Button(L("Dodaj")) {
                        let name = newProfileName.trimmingCharacters(in: .whitespaces)
                        let profile = store.addProfile(copying: store.active, label: name)
                        newProfileName = ""
                        store.activate(profile.id, logbook: logbook)
                        openWindow(id: "profile")                // od razu do uzupełnienia
                    }
                    .disabled(newProfileName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                Text(L("Nowy profil jest kopią aktywnego - zmień w nim tylko to, co inne."))
                    .font(.caption2).foregroundStyle(.secondary)
            }
            .padding(4)
        }
    }

    private var activitiesBox: some View {
        GroupBox(L("Aktywności")) {
            VStack(alignment: .leading, spacing: 6) {
                List {
                    ForEach(store.activities) { activity in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(activity.name).bold()
                                Text(summary(activity)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                            Spacer()
                            Button(L("Włącz")) { store.start(activity, logbook: logbook, rig: rig) }
                            Button { editingActivity = activity } label: { Image(systemName: "pencil") }
                                .buttonStyle(.borderless)
                            Button { store.deleteActivity(activity.id) } label: { Image(systemName: "trash") }
                                .buttonStyle(.borderless)
                        }
                    }
                }
                .frame(minHeight: 260)
                HStack {
                    Button(L("Nowa aktywność…")) {
                        editingActivity = StationActivity(name: "", profileID: store.activeID, rigID: rig.selectedID,
                                                          panel: nil)
                    }
                    Spacer()
                }
                Text(L("Aktywność przełącza jednym kliknięciem profil stacji, radio i panel (np. POTA, Zawody, FT8)."))
                    .font(.caption2).foregroundStyle(.secondary)
            }
            .padding(4)
        }
    }

    private func summary(_ activity: StationActivity) -> String {
        var parts: [String] = []
        if let profile = store.profiles.first(where: { $0.id == activity.profileID }) { parts.append(profile.label) }
        if let radio = rig.profiles.first(where: { $0.id == activity.rigID }) { parts.append(radio.name) }
        if let panel = activity.panel.flatMap(SidebarItem.init(rawValue:)) { parts.append(panel.title) }
        return parts.isEmpty ? L("bez zmian") : parts.joined(separator: " · ")
    }
}

private struct ActivityForm: View {
    @State var activity: StationActivity
    let profiles: [StationProfile]
    let rigs: [RigProfile]
    let panels: [SidebarItem]
    let onSave: (StationActivity) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("Aktywność")).font(.title3.bold())
            Form {
                TextField(L("Nazwa"), text: $activity.name)
                Picker(L("Profil stacji"), selection: $activity.profileID) {
                    Text(L("bez zmiany")).tag(UUID?.none)
                    ForEach(profiles) { Text($0.label + "  " + $0.call).tag(UUID?.some($0.id)) }
                }
                Picker(L("Radio"), selection: $activity.rigID) {
                    Text(L("bez zmiany")).tag(UUID?.none)
                    ForEach(rigs) { Text($0.name).tag(UUID?.some($0.id)) }
                }
                Toggle(L("Połącz z radiem"), isOn: $activity.connectRig)
                    .disabled(activity.rigID == nil)
                Picker(L("Panel"), selection: $activity.panel) {
                    Text(L("bez zmiany")).tag(String?.none)
                    ForEach(panels) { Text($0.title).tag(String?.some($0.rawValue)) }
                }
            }
            .formStyle(.grouped)
            HStack {
                Spacer()
                Button(L("Anuluj"), role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(L("Zapisz")) {
                    activity.name = activity.name.trimmingCharacters(in: .whitespaces)
                    onSave(activity)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(activity.name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 460)
    }
}
