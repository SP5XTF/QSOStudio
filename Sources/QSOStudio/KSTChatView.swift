import SwiftUI

// MARK: - Panel „Czat ON4KST”

struct KSTChatPanel: View {
    @ObservedObject var chat: KSTChat
    @ObservedObject var logbook: LogbookStore
    @ObservedObject private var rotator = RotatorController.shared
    @State private var input = ""
    @State private var privateTo = ""
    @State private var password = ""
    @State private var userFilter = ""
    @State private var userSelection: String?
    @State private var sortOrder = [KeyPathComparator(\KSTChat.User.distanceSort)]
    @State private var onlyMentions = false

    var body: some View {
        VStack(spacing: 8) {
            topBar
            if chat.state == .disconnected && !chat.hasPassword {
                loginForm
            }
            HSplitView {
                messagesView.frame(minWidth: 360)
                usersView.frame(minWidth: 300, idealWidth: 380)
            }
        }
        .padding(10)
        .onAppear {
            chat.markRead()
            if chat.autoConnect, chat.state == .disconnected, chat.hasPassword { chat.connect(myGrid: logbook.myGrid) }
        }
    }

    // MARK: Pasek

    private var topBar: some View {
        HStack(spacing: 10) {
            Text(L("CZAT ON4KST")).font(.caption.bold()).foregroundStyle(Theme.header)
            Picker("", selection: $chat.room) {
                ForEach(Array(KSTChat.rooms.enumerated()), id: \.offset) { index, name in Text(name).tag(index + 1) }
            }
            .labelsHidden()
            .frame(width: 190)
            .disabled(chat.state != .disconnected)
            if chat.state == .disconnected {
                Button(L("Połącz")) { chat.connect(myGrid: logbook.myGrid) }
                    .disabled(!chat.hasPassword)
            } else {
                Button(L("Rozłącz")) { chat.disconnect() }
            }
            Circle().fill(chat.state == .connected ? Color.green : (chat.state == .connecting ? Color.orange : Color.secondary))
                .frame(width: 8, height: 8)
            Text(chat.status).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            Spacer()
            Toggle(L("Tylko z moim znakiem"), isOn: $onlyMentions)
            Toggle(L("Dźwięk przy moim znaku"), isOn: $chat.alertOnMention)
            Toggle(L("Łącz przy otwarciu"), isOn: $chat.autoConnect)
            Menu {
                Text(L("Konto: {1}", chat.username.isEmpty ? "–" : chat.username.uppercased()))
                Button(L("Usuń hasło")) {
                    Keychain.delete(service: KSTChat.keychainService, account: chat.username.uppercased())
                    chat.disconnect()
                    chat.objectWillChange.send()
                }
            } label: { Image(systemName: "person.crop.circle") }
            .menuStyle(.borderlessButton)
            .frame(width: 34)
        }
        .controlSize(.small)
    }

    private var loginForm: some View {
        GroupBox {
            HStack(spacing: 8) {
                TextField(L("Znak (login ON4KST)"), text: $chat.username)
                    .textFieldStyle(.roundedBorder).frame(width: 160)
                SecureField(L("Hasło"), text: $password)
                    .textFieldStyle(.roundedBorder).frame(width: 160)
                Button(L("Zapisz i połącz")) {
                    chat.setPassword(password)
                    password = ""
                    chat.connect(myGrid: logbook.myGrid)
                }
                .disabled(chat.username.isEmpty || password.isEmpty)
                Link(L("Załóż konto"), destination: URL(string: "http://www.on4kst.org/chat/")!)
                Spacer()
                Text(L("Hasło jest w pęku kluczy macOS. Lokator z profilu stacji ({1}) wysyłany jest na czat (/set qra).",
                       logbook.myGrid.isEmpty ? "–" : logbook.myGrid.uppercased()))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    // MARK: Wiadomości

    private var visibleMessages: [KSTChat.Message] {
        onlyMentions ? chat.messages.filter { $0.mentionsMe || $0.mine } : chat.messages
    }

    private var messagesView: some View {
        VStack(spacing: 6) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(visibleMessages) { message in messageRow(message).id(message.id) }
                    }
                    .padding(6)
                    .textSelection(.enabled)
                }
                .background(RoundedRectangle(cornerRadius: 6).fill(Color.black.opacity(0.25)))
                .onChange(of: chat.messages.count) { _ in
                    if let last = visibleMessages.last { proxy.scrollTo(last.id, anchor: .bottom) }
                    chat.markRead()
                }
            }
            HStack(spacing: 6) {
                if !privateTo.isEmpty {
                    HStack(spacing: 3) {
                        Text(verbatim: "→ " + privateTo).font(.caption.bold())
                        Button { privateTo = "" } label: { Image(systemName: "xmark.circle.fill") }.buttonStyle(.plain)
                    }
                    .padding(.horizontal, 6).padding(.vertical, 3)
                    .background(Capsule().fill(Color.accentColor.opacity(0.25)))
                    .help(L("Wiadomość tylko do tej stacji (/cq ZNAK)"))
                }
                TextField(privateTo.isEmpty ? L("Wiadomość do wszystkich (albo /polecenie)") : L("Wiadomość do {1}", privateTo),
                          text: $input)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(send)
                    .disabled(chat.state != .connected)
                Button(L("Wyślij")) { send() }
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(chat.state != .connected || input.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func messageRow(_ m: KSTChat.Message) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(m.time).font(.caption.monospacedDigit()).foregroundStyle(.secondary).frame(width: 36, alignment: .leading)
            if m.sender.isEmpty {
                Text(m.text).font(.caption).foregroundStyle(.secondary)
            } else {
                Text(m.sender).bold()
                    .foregroundStyle(m.mine ? Color.accentColor : (m.mentionsMe ? Color.red : Color.primary))
                    .onTapGesture { selectCall(m.sender) }
                    .help(m.name.isEmpty ? m.sender : m.sender + " – " + m.name)
                Text(m.text)
                    .foregroundStyle(m.mentionsMe ? Color.red : Color.primary)
                    .fontWeight(m.mentionsMe ? .semibold : .regular)
            }
            Spacer(minLength: 0)
        }
        .font(.system(size: 12))
        .padding(.vertical, 1)
        .background(m.mentionsMe ? Color.red.opacity(0.10) : Color.clear)
        .contextMenu {
            if !m.sender.isEmpty, !m.mine {
                Button(L("Odpisz {1}", m.sender)) { privateTo = m.sender }
                Button(L("Do formularza dziennika")) { selectCall(m.sender) }
            }
        }
    }

    private func send() {
        let text = input.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        if !privateTo.isEmpty, !text.hasPrefix("/") { chat.sendPrivate(to: privateTo, text) } else { chat.sendText(text) }
        input = ""
    }

    // MARK: Stacje

    private var filteredUsers: [KSTChat.User] {
        let filter = userFilter.uppercased().trimmingCharacters(in: .whitespaces)
        return chat.users
            .filter { filter.isEmpty || $0.call.contains(filter) || $0.grid.hasPrefix(filter) || $0.info.uppercased().contains(filter) }
            .sorted(using: sortOrder)
    }

    private var usersView: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(L("Stacje: {1}", chat.users.count)).font(.caption.bold())
                TextField(L("Szukaj znaku / lokatora"), text: $userFilter).textFieldStyle(.roundedBorder)
            }
            Table(filteredUsers, selection: $userSelection, sortOrder: $sortOrder) {
                TableColumn(L("Znak"), value: \.call) { u in
                    Text(u.call).bold().foregroundStyle(u.away ? Color.secondary : Color.primary)
                }
                .width(min: 70, ideal: 85)
                TableColumn(L("Lokator"), value: \.grid) { u in Text(u.grid).monospaced() }.width(min: 50, ideal: 60)
                TableColumn("km", value: \.distanceSort) { u in
                    Text(u.distanceKm.map { String(format: "%.0f", $0) } ?? "–").monospacedDigit()
                }
                .width(min: 40, ideal: 50)
                TableColumn(L("Az")) { u in
                    Text(u.bearing.map { String(format: "%.0f°", $0) } ?? "–").monospacedDigit()
                }
                .width(min: 36, ideal: 42)
                TableColumn(L("Opis")) { u in Text(u.info).foregroundStyle(.secondary) }
            }
            .contextMenu(forSelectionType: String.self) { ids in
                if let call = ids.first, let user = chat.users.first(where: { $0.call == call }) {
                    Button(L("Wiadomość do {1}", call)) { privateTo = call }
                    Button(L("Do formularza dziennika")) { selectCall(call) }
                    if let bearing = user.bearing, rotator.isReady {
                        Button(L("Obróć antenę na {1}°", Int(bearing.rounded()))) { rotator.rotate(to: bearing) }
                    }
                }
            } primaryAction: { ids in
                if let call = ids.first { privateTo = call }
            }
            Text(L("Dwuklik: wiadomość do stacji. Prawy przycisk: dziennik, obrót anteny. Znak szary - stacja nieobecna."))
                .font(.caption2).foregroundStyle(.secondary)
        }
    }

    private func selectCall(_ call: String) {
        logbook.prefill(call)
        if let user = chat.users.first(where: { $0.call == call }) {
            CallLookup.shared.request(call, using: AppServices.shared.qrz, gridHint: user.grid, debounce: false)
        }
    }
}
