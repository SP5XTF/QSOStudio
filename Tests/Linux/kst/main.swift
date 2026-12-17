import Foundation
var passed = 0, failed = 0
func check(_ c: Bool, _ n: String, _ d: @autoclosure () -> String = "") { print(c ? "✓" : "·", n); if c { passed += 1 } else { failed += 1; print("   ✗ \(n) \(d())") } }
/// Krótkie kroki pętli zdarzeń (na Linuksie wybudzenie z innego wątku bywa gubione).
@MainActor func pump(_ seconds: Double, until cond: () -> Bool) -> Bool {
    let end = Date().addingTimeInterval(seconds)
    while Date() < end {
        if cond() { return true }
        _ = RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.02))
    }
    return cond()
}
@MainActor func hasMessage(_ chat: KSTChat, _ pred: (KSTChat.Message) -> Bool) -> Bool {
    for msg in chat.messages where pred(msg) { return true }
    return false
}
@MainActor func run() {
    // monity
    check(KSTChat.prompt(in: "Login:") == .login && KSTChat.prompt(in: "Login: ") == .login, "monit Login")
    check(KSTChat.prompt(in: "Password:\r") == .password, "monit Password z CR")
    check(KSTChat.prompt(in: "Your choice           :") == .choice, "monit wyboru pokoju")
    check(KSTChat.prompt(in: "Wrong password!") == .wrongPassword && KSTChat.prompt(in: "Unknown user SP0XX") == .unknownUser, "błędy logowania")
    check(KSTChat.prompt(in: "1200Z DL1ABC Hans> hello") == nil, "zwykła linia to nie monit")

    let chat = KSTChat.shared
    chat.username = "sp5xtf"
    chat.room = 2
    chat.setPassword("tajne")
    // port serwera testowego zamiast 23000: zmieniamy przez host z zamiennika - patrz NWEndpoint
    chat.connect(myGrid: "KO02MF")
    check(pump(5) { chat.state == .connected }, "połączono i zalogowano", "status: \(chat.status)")
    check(pump(5) { chat.users.count == 3 }, "lista stacji po /sh us", "\(chat.users.map(\.call))")
    check(chat.users.first { $0.call == "G4XYZ" }?.away == true, "nieobecny w nawiasie")
    check(chat.users.first { $0.call == "DL1ABC" }.map { ($0.distanceKm ?? 0) > 500 } == true, "odległość policzona")
    check(pump(5) { hasMessage(chat) { $0.sender == "OK1KZ" } }, "wiadomości z czatu", "\(chat.messages.map(\.text))")
    check(chat.messages.first { $0.sender == "OK1KZ" }?.mentionsMe == true && chat.unreadMentions == 1, "wzmianka o mnie")
    let mentionCount = AlertCenter.shared.mentions.count
    check(mentionCount == 1, "powiadomienie o wzmiance")
    let qra = hasMessage(chat) { $0.sender.isEmpty && $0.text.hasPrefix("QRA set") }
    check(qra, "odpowiedź na /set qra jako komunikat")
    chat.sendText("hello all")
    check(pump(5) { hasMessage(chat) { $0.mine && $0.text == "hello all" } }, "własna wiadomość wraca jako moja")
    chat.sendPrivate(to: "dl1abc", "tnx")
    check(pump(5) { hasMessage(chat) { $0.sender.isEmpty && $0.text.hasPrefix("Message sent") } }, "/cq jako polecenie z odpowiedzią")
    chat.disconnect()
    check(chat.state == .disconnected, "rozłączenie")

    // złe hasło
    chat.setPassword("zle")
    chat.connect(myGrid: "KO02MF")
    check(pump(5) { chat.status.hasPrefix("ON4KST: błędne hasło") }, "złe hasło → komunikat", chat.status)
    check(chat.state == .disconnected, "po złym haśle rozłączony")
    // nieznany użytkownik
    chat.username = "SP0XX"; chat.setPassword("x")
    chat.connect(myGrid: "KO02MF")
    check(pump(5) { chat.status.hasPrefix("ON4KST: nieznany użytkownik") }, "nieznany użytkownik → komunikat", chat.status)

    print("Testy ON4KST: \(passed) OK, \(failed) błędów")
    exit(failed == 0 ? 0 : 1)

}
MainActor.assumeIsolated { run() }
