import Foundation
import Network
import CoreLocation

// MARK: - Czat ON4KST (UKF i mikrofale)

/// Klient czatu ON4KST (www.on4kst.org, telnet 23000). Protokół jak w QLog (OK1MLG):
/// monity „Login:”, „Password:”, „Your choice …:” (numer czatu), linie „HHMMZ ZNAK Imię> tekst”,
/// koniec odpowiedzi na polecenie - linia „HHMMZ MÓJZNAK <nazwa czatu> chat>”.
/// Polecenia: `/sh us` (lista użytkowników: „ZNAK LOKATOR opis”, znak w nawiasie - nieobecny),
/// `/set qra LOKATOR`, `/cq ZNAK tekst` (wiadomość do stacji).
@MainActor
final class KSTChat: ObservableObject {
    static let shared = KSTChat()
    static let host = "www.on4kst.org"
    static let port: UInt16 = 23000
    static let keychainService = "QSOStudio.ON4KST"

    static let rooms = ["50/70 MHz", "144/432 MHz", "Microwave", "EME/JT65", "Low Band (160-80m)",
                        "50 MHz IARU Region 3", "50 MHz IARU Region 2", "144/432 MHz IARU R 2", "144/432 MHz IARU R 3",
                        "kHz (2000-630m)", "Warc (30,17,12m)", "28 MHz", "40 MHz"]

    struct Message: Identifiable {
        let id = UUID()
        let time: String
        let sender: String          // pusty - komunikat serwera / odpowiedź na polecenie
        let name: String
        let text: String
        /// Wiadomość zawiera mój znak (do mnie albo o mnie).
        let mentionsMe: Bool
        let mine: Bool
    }

    struct User: Identifiable, Hashable {
        var id: String { call }
        let call: String
        let grid: String
        let info: String
        let away: Bool
        let distanceKm: Double?
        let bearing: Double?
        var distanceSort: Double { distanceKm ?? 99_999 }
    }

    enum State { case disconnected, connecting, connected }

    @Published private(set) var state: State = .disconnected
    @Published private(set) var messages: [Message] = []
    @Published private(set) var users: [User] = []
    @Published private(set) var status = "" { didSet { if !status.isEmpty, status != oldValue { AppLog.info("ON4KST", status) } } }
    @Published private(set) var unreadMentions = 0

    @Published var username: String { didSet { d.set(username, forKey: "kst.user") } }
    @Published var room: Int { didSet { d.set(room, forKey: "kst.room") } }
    @Published var autoConnect: Bool { didSet { d.set(autoConnect, forKey: "kst.auto") } }
    @Published var alertOnMention: Bool { didSet { d.set(alertOnMention, forKey: "kst.alert") } }

    var hasPassword: Bool { !username.isEmpty && Keychain.exists(service: Self.keychainService, account: username.uppercased()) }

    func setPassword(_ value: String) {
        guard !username.isEmpty else { return }
        Keychain.set(value, service: Self.keychainService, account: username.uppercased())
        objectWillChange.send()
    }

    private let d = UserDefaults.standard
    private var connection: NWConnection?
    private var buffer = ""
    private enum Command { case none, login, setGrid, users, user }
    private var current: Command = .none
    private var queue: [(Command, String)] = []
    private var commandLines: [String] = []
    private var usersTimer: Timer?
    private var myGrid = ""
    private var password = ""
    /// Numer próby połączenia - rośnie przy każdym rozłączeniu.
    private var attempt = 0

    /// Monity serwera przy logowaniu i błędy logowania.
    enum Prompt: Equatable { case login, password, choice, unknownUser, wrongPassword }

    private init() {
        username = d.string(forKey: "kst.user") ?? ""
        room = d.object(forKey: "kst.room") as? Int ?? 2
        autoConnect = d.bool(forKey: "kst.auto")
        alertOnMention = d.object(forKey: "kst.alert") as? Bool ?? true
    }

    var roomName: String { Self.rooms[max(0, min(Self.rooms.count - 1, room - 1))] }

    // MARK: Połączenie

    func connect(myGrid: String) {
        disconnect()
        state = .connecting
        let attempt = self.attempt
        let account = username.uppercased()
        Task { [weak self] in
            let password = account.isEmpty ? nil : await Keychain.get(service: Self.keychainService, account: account)
            guard let self, self.attempt == attempt else { return }          // w czasie odczytu rozłączono albo połączono ponownie
            guard let password, !password.isEmpty else {
                self.state = .disconnected
                self.status = L("Podaj znak i hasło ON4KST (konto zakłada się na www.on4kst.org).")
                return
            }
            self.open(password: password, myGrid: myGrid)
        }
    }

    private func open(password: String, myGrid: String) {
        self.myGrid = myGrid.uppercased()
        self.password = password
        let connection = NWConnection(host: NWEndpoint.Host(Self.host), port: NWEndpoint.Port(rawValue: Self.port)!, using: .tcp)
        self.connection = connection
        state = .connecting
        status = L("Łączenie z {1}…", Self.host)
        connection.stateUpdateHandler = { [weak self] newState in
            Task { @MainActor [weak self] in
                guard let self, self.connection === connection else { return }
                switch newState {
                case .failed(let error):
                    self.status = L("ON4KST: {1}", error.localizedDescription)
                    self.disconnect(keepStatus: true)
                case .cancelled:
                    if self.state != .disconnected { self.disconnect(keepStatus: true) }
                default: break
                }
            }
        }
        connection.start(queue: .global(qos: .utility))
        receive(connection)
    }

    func disconnect(keepStatus: Bool = false) {
        attempt += 1
        usersTimer?.invalidate()
        usersTimer = nil
        if let connection, state == .connected { send(raw: "/quit", on: connection) }
        connection?.cancel()
        connection = nil
        state = .disconnected
        current = .none
        queue.removeAll()
        commandLines.removeAll()
        buffer = ""
        password = ""
        if !keepStatus { status = "" }
    }

    private func receive(_ connection: NWConnection) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 16_384) { [weak self] data, _, isComplete, error in
            Task { @MainActor [weak self] in
                guard let self, self.connection === connection else { return }
                if let data, !data.isEmpty {
                    // serwer bywa w Latin-1; UTF-8 z zastąpieniem błędnych bajtów
                    let text = String(data: data, encoding: .utf8) ?? String(decoding: data, as: UTF8.self)
                    self.handle(text.replacingOccurrences(of: "\0", with: ""))
                }
                if isComplete || error != nil {
                    self.status = L("Serwer ON4KST zamknął połączenie")
                    self.disconnect(keepStatus: true)
                    return
                }
                self.receive(connection)
            }
        }
    }

    private func handle(_ text: String) {
        // serwer kończy linie CRLF; w Swifcie „\r\n” to jeden znak (Character), więc podział po „\n” by go nie widział
        buffer += text.replacingOccurrences(of: "\r", with: "")
        // monit bez znaku nowej linii na końcu bufora („Login: ”) - serwer czeka na odpowiedź w tej samej linii
        let tail = buffer.split(separator: "\n", omittingEmptySubsequences: false).last.map(String.init) ?? ""
        if state != .connected, let prompt = Self.prompt(in: tail), [.login, .password, .choice].contains(prompt) {
            buffer = ""
            answer(prompt)
            return
        }
        while let range = buffer.range(of: "\n") {
            let line = buffer[..<range.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
            buffer = String(buffer[range.upperBound...])
            process(line)
            if connection == nil { return }
        }
    }

    /// Odpowiedź na monit logowania albo zakończenie przy błędzie.
    private func answer(_ prompt: Prompt) {
        guard let connection else { return }
        switch prompt {
        case .login: send(raw: username.uppercased(), on: connection)
        case .password: send(raw: password, on: connection)
        case .choice: command(.login, String(room))
        case .unknownUser:
            status = L("ON4KST: nieznany użytkownik {1}", username.uppercased())
            disconnect(keepStatus: true)
        case .wrongPassword:
            status = L("ON4KST: błędne hasło")
            disconnect(keepStatus: true)
        }
    }

    private func process(_ line: String) {
        guard !line.isEmpty else { return }
        // monity logowania jako pełne linie („Login:\r\n”) - tak wysyła je serwer ON4KST
        if state != .connected, let prompt = Self.prompt(in: line) {
            answer(prompt)
            return
        }
        let me = username.uppercased()
        if Self.isPrompt(line, me: me, room: roomName) {
            finishCommand()
            return
        }
        if let message = Self.parseChatLine(line, me: me) {
            append(message)
            return
        }
        if current != .none { commandLines.append(line) }
    }

    private func finishCommand() {
        let lines = commandLines
        commandLines.removeAll()
        switch current {
        case .login:
            state = .connected
            status = L("Połączony: {1}", roomName)
            if !lines.isEmpty { append(serverMessage(lines.suffix(6).joined(separator: "\n"))) }
            if !myGrid.isEmpty { command(.setGrid, "/set qra " + myGrid) }
            command(.users, "/sh us")
            usersTimer?.invalidate()
            usersTimer = Timer.scheduledTimer(withTimeInterval: 180, repeats: true) { [weak self] _ in
                Task { @MainActor [weak self] in self?.command(.users, "/sh us") }
            }
        case .users:
            parseUsers(lines)
        case .user, .setGrid:
            if !lines.isEmpty { append(serverMessage(lines.joined(separator: "\n"))) }
        case .none:
            break
        }
        current = .none
        if !queue.isEmpty {
            let next = queue.removeFirst()
            command(next.0, next.1)
        }
    }

    private func serverMessage(_ text: String) -> Message {
        Message(time: Self.utcHHMM(), sender: "", name: "", text: text, mentionsMe: false, mine: false)
    }

    private func append(_ message: Message) {
        messages.append(message)
        if messages.count > 1500 { messages.removeFirst(messages.count - 1500) }
        if message.mentionsMe {
            unreadMentions += 1
            if alertOnMention { AlertCenter.shared.chatMention(from: message.sender, text: message.text) }
        }
    }

    func markRead() { unreadMentions = 0 }

    private func parseUsers(_ lines: [String]) {
        let list = Self.parseUsers(lines, myGrid: myGrid)
        if !list.isEmpty { users = list }
    }

    // MARK: Rozbiór linii (statyczne - testowane bez sieci)

    /// Monit logowania albo błąd w linii (z końcówką bufora bez nowej linii też).
    nonisolated static func prompt(in line: String) -> Prompt? {
        let t = line.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.hasPrefix("Login:") || t.hasSuffix("Login:") { return .login }
        if t.hasPrefix("Password:") || t.hasSuffix("Password:") { return .password }
        if t.hasPrefix("Your choice") && t.hasSuffix(":") { return .choice }
        if t.hasPrefix("Unknown user") { return .unknownUser }
        if t.hasPrefix("Wrong password") { return .wrongPassword }
        return nil
    }

    /// Koniec odpowiedzi na polecenie: „1234Z SP5XTF 144/432 MHz chat>”.
    nonisolated static func isPrompt(_ line: String, me: String, room: String) -> Bool {
        line.range(of: #"^\d{4}Z "# + NSRegularExpression.escapedPattern(for: me) + " "
                   + NSRegularExpression.escapedPattern(for: room) + " chat>", options: .regularExpression) != nil
    }

    /// Linia czatu „1234Z ZNAK Imię> tekst”; nil - inna linia (odpowiedź serwera, lista użytkowników).
    nonisolated static func parseChatLine(_ line: String, me: String) -> Message? {
        let parts = captures(line, #"^(\d{4})Z (\S+) ?([^>]*)> ?(.*)$"#)
        guard parts.count == 4 else { return nil }
        let sender = parts[1].uppercased()
        return Message(time: parts[0], sender: sender, name: parts[2].trimmingCharacters(in: .whitespaces),
                       text: parts[3], mentionsMe: mentions(parts[3], me) && sender != me, mine: sender == me)
    }

    /// Lista z „/sh us”: „ZNAK LOKATOR opis” (znak w nawiasie - nieobecny); odległość i azymut od mojego lokatora.
    nonisolated static func parseUsers(_ lines: [String], myGrid: String) -> [User] {
        let home = Geo.coordinate(fromGrid: myGrid)
        var list: [User] = []
        for line in lines {
            let fields = line.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: true).map(String.init)
            guard fields.count >= 2, fields[0].count >= 3 else { continue }
            let rawCall = fields[0]
            let away = rawCall.hasPrefix("(")
            let call = rawCall.trimmingCharacters(in: CharacterSet(charactersIn: "()")).uppercased()
            let grid = fields[1].uppercased()
            guard grid.range(of: #"^[A-R]{2}[0-9]{2}([A-X]{2})?$"#, options: .regularExpression) != nil else { continue }
            var distance: Double?
            var bearing: Double?
            if let home, let there = Geo.coordinate(fromGrid: grid) {
                distance = Geo.distanceKm(home, there)
                bearing = Geo.bearing(home, there)
            }
            list.append(User(call: call, grid: grid, info: fields.count > 2 ? fields[2].trimmingCharacters(in: .whitespaces) : "",
                             away: away, distanceKm: distance, bearing: bearing))
        }
        return list
    }

    // MARK: Wysyłanie

    /// Tekst z pola: „/…” - polecenie serwera, inaczej wiadomość do wszystkich.
    func sendText(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, state == .connected, let connection else { return }
        if trimmed.hasPrefix("/") {
            command(.user, trimmed)
        } else {
            send(raw: trimmed, on: connection)
        }
    }

    /// Wiadomość do jednej stacji (/cq ZNAK tekst).
    func sendPrivate(to call: String, _ text: String) {
        sendText("/cq " + call.uppercased() + " " + text)
    }

    private func command(_ cmd: Command, _ text: String) {
        guard let connection else { return }
        if current != .none {
            queue.append((cmd, text))
            return
        }
        current = cmd
        send(raw: text, on: connection)
    }

    private func send(raw text: String, on connection: NWConnection) {
        let data = (text + "\r\n").data(using: .isoLatin1, allowLossyConversion: true) ?? Data()
        connection.send(content: data, completion: .contentProcessed { _ in })
    }

    // MARK: Pomocnicze

    nonisolated static func mentions(_ text: String, _ call: String) -> Bool {
        guard !call.isEmpty else { return false }
        let base = QRZClient.baseCall(call)
        return text.uppercased().range(of: #"(^|[^A-Z0-9])"# + NSRegularExpression.escapedPattern(for: base) + #"($|[^A-Z0-9])"#,
                                       options: .regularExpression) != nil
    }

    nonisolated static func captures(_ text: String, _ pattern: String) -> [String] {
        guard let re = try? NSRegularExpression(pattern: pattern),
              let m = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return [] }
        return (1..<m.numberOfRanges).map { i in
            Range(m.range(at: i), in: text).map { String(text[$0]) } ?? ""
        }
    }

    static func utcHHMM() -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "HHmm"
        return f.string(from: Date())
    }
}
