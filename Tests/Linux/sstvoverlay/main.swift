import Foundation

// Napisy na obrazie SSTV i odpowiedź z miniaturką: prawdziwe SSTVOverlay.swift i SSTVManager (bez nadawania i plików).
var passed = 0, failed = 0
func check(_ ok: Bool, _ name: String) {
    if ok { passed += 1 } else { failed += 1; print("  ✗ \(name)") }
}
func near(_ a: Double, _ b: Double, _ tolerance: Double = 0.01) -> Bool { abs(a - b) < tolerance }

// MARK: geometria
let canvas = CGSize(width: 320, height: 256)
let full = CGRect(origin: .zero, size: canvas)
let box = CGSize(width: 100, height: 40)
var style = SSTVOverlayStyle(x: 0, y: 0, size: 0.1, color: 0xFFFFFF)
check(near(SSTVOverlayGeometry.frame(box, style: style, in: canvas).minX, 9.6), "x = 0: lewy margines")
style.x = 1; style.y = 1
check(near(SSTVOverlayGeometry.frame(box, style: style, in: canvas).maxX, 310.4), "x = 1: prawy margines")
check(full.contains(SSTVOverlayGeometry.frame(CGSize(width: 290, height: 40), style: style, in: canvas)), "dłuższy napis po prawej zostaje w obrazie")
style.x = 0.3; style.y = 0.6
let middle = SSTVOverlayGeometry.frame(box, style: style, in: canvas)
let back = SSTVOverlayGeometry.position(origin: middle.origin, size: box, in: canvas, current: style)
check(near(back.x, 0.3) && near(back.y, 0.6), "położenie z ramki i z powrotem")
let outside = SSTVOverlayGeometry.position(origin: CGPoint(x: -500, y: 900), size: box, in: canvas, current: style)
check(outside.x == 0 && outside.y == 1, "przeciągnięcie poza obraz zatrzymuje się na brzegu")
let wide = SSTVOverlayGeometry.position(origin: .zero, size: CGSize(width: 320, height: 40), in: canvas, current: style)
check(wide.x == 0.3 && wide.y == 0, "napis na całą szerokość zachowuje położenie w poziomie")
check(SSTVOverlayGeometry.fit(box, in: canvas) == 1 && SSTVOverlayGeometry.fit(CGSize(width: 640, height: 10), in: canvas) < 0.5, "za szeroki element jest zmniejszany")
let fitted = SSTVOverlayGeometry.aspectFit(canvas, in: CGSize(width: 240, height: 190))
check(near(fitted.width, 237.5) && near(fitted.minX, 1.25) && fitted.minY == 0, "obraz w polu podglądu")
let frames: [SSTVOverlayElement: CGRect] = [.thumbnail: full, .call: CGRect(x: 10, y: 10, width: 50, height: 20)]
check(SSTVOverlayGeometry.element(at: CGPoint(x: 20, y: 20), frames: frames) == .call, "napis nad miniaturką")
check(SSTVOverlayGeometry.element(at: CGPoint(x: 200, y: 200), frames: frames) == .thumbnail, "miniaturka")
check(SSTVOverlayGeometry.element(at: CGPoint(x: 400, y: 20), frames: frames) == nil, "obok")
check(SSTVOverlayGeometry.reportText(call: "hf5p ", report: "595") == "HF5P\n595", "znak i raport")
check(SSTVOverlayGeometry.reportText(call: "", report: "595") == "595", "sam raport")
check(SSTVOverlayStyle(x: 0, y: 0, size: 0, color: 0x0000FF).needsLightShadow, "granatowy napis - jasny cień")
check(!SSTVOverlayStyle(x: 0, y: 0, size: 0, color: 0xFFFF00).needsLightShadow, "żółty napis - ciemny cień")

// MARK: układ i jego zapis
var layout = SSTVOverlayLayout(isReply: false)
check(layout.isDefault, "nowy układ jest domyślny")
layout[.call] = SSTVOverlayStyle(x: 3, y: -1, size: 9, color: 0x1FF0000)
check(layout[.call] == SSTVOverlayStyle(x: 1, y: 0, size: 0.35, color: 0xFF0000), "wartości spoza zakresu")
check(SSTVOverlayLayout(isReply: false, data: layout.data) == layout, "zapis i odczyt")
check(SSTVOverlayLayout(isReply: false, data: Data("śmieci".utf8)).isDefault, "uszkodzony zapis - układ domyślny")
let foreign = Data(#"{"nowy":{"x":0,"y":0,"size":0.1,"color":1}}"#.utf8)
check(SSTVOverlayLayout(isReply: false, data: foreign).isDefault, "nieznany element pominięty")
check(SSTVOverlayStyle.rgb(SSTVOverlayStyle(x: 0, y: 0, size: 0, color: 0x12AB9F).nsColor) == 0x12AB9F, "kolor tam i z powrotem")

// MARK: program
@MainActor func program() {
    let keys = ["sstvLayout", "sstvReplyLayout", "sstvOverlay", "sstvOverlayCall", "sstvTXMode"]
    keys.forEach { UserDefaults.standard.removeObject(forKey: $0) }
    defer { keys.forEach { UserDefaults.standard.removeObject(forKey: $0) } }
    let sstv = SSTVManager()
    let audio = AudioManager(), cat = CATClient()
    sstv.attach(audio: audio, cat: cat, callsign: { "sp5xtf" })
    sstv.txSource = CGImage(width: 1000, height: 500, id: 1)
    Canvas.reset()
    sstv.overlayText = "CQ SSTV"
    check(sstv.overlayElements == [.text, .call], "zwykły obraz: tekst i znak")
    check(Canvas.texts.map(\.text) == ["CQ SSTV", "SP5XTF"], "oba napisy narysowane")
    let call = Canvas.texts[1]
    check(near(call.font, 256.0 / 7) && call.rect.minY > 128 && call.rect.minX < 12, "znak domyślnie u góry po lewej, jak dotąd")
    check(Canvas.texts[0].rect.maxY < 64 && Canvas.texts[0].color == NSColor(srgbRed: 1, green: 1, blue: 0, alpha: 1), "tekst na dole, żółty")
    check(Canvas.images.first.map { near($0.rect.width, 512) && near($0.rect.midX, 160) } == true, "zdjęcie wypełnia obraz")
    check(sstv.txFrame.count == 320 * 256 * 3, "obraz do nadania")

    Canvas.reset()
    sstv.moveOverlay(.call, to: CGPoint(x: 5000, y: 5000))
    sstv.overlayLayout[.call].color = 0x00FF00
    let moved = Canvas.texts.last!
    check(moved.rect.maxX > 305 && moved.rect.minY < 12 && moved.color.greenComponent == 1 && moved.color.redComponent == 0, "znak przeniesiony i zielony")
    check(!Canvas.images.contains { $0.id == 1 }, "przesuwanie nie skaluje zdjęcia od nowa")
    let target = CGPoint(x: 60, y: 90)
    sstv.moveOverlay(.call, to: target)
    check(near(sstv.overlayFrames[.call]!.minX, 60, 0.5) && near(sstv.overlayFrames[.call]!.minY, 90, 0.5), "napis tam, gdzie kursor")
    sstv.txVIS = 95
    check(sstv.txFrame.count == 640 * 496 * 3 && Canvas.images.contains { $0.id == 1 }, "zmiana trybu skaluje zdjęcie od nowa")
    sstv.txVIS = 60
    let normal = sstv.overlayLayout

    sstv.replyToReceived()
    check(sstv.replyImage == nil, "bez odebranego obrazu nie ma odpowiedzi")
    sstv.rxImage = CGImage(width: 320, height: 256, id: 42)
    sstv.receiving = true
    sstv.replyToReceived()
    check(sstv.replyImage == nil, "w trakcie odbioru nie ma odpowiedzi")
    sstv.receiving = false
    sstv.logChanged(call: "HF5P", report: "")
    Canvas.reset()
    sstv.replyToReceived()
    check(sstv.overlayElements == [.thumbnail, .report, .call], "odpowiedź: miniaturka, znak i raport, mój znak")
    check(Canvas.texts.contains { $0.text == "HF5P\n595" }, "znak z dziennika i domyślny raport")
    let thumb = Canvas.images.last { $0.id == 42 }
    check(thumb.map { $0.rect.minX < 14 && $0.rect.minY < 14 && near($0.rect.width / $0.rect.height, 1.25, 0.06) } == true, "miniaturka w lewym dolnym rogu, z proporcjami")
    let f = sstv.overlayFrames
    check(!f[.thumbnail]!.intersects(f[.call]!) && !f[.thumbnail]!.intersects(f[.report]!) && !f[.report]!.intersects(f[.call]!), "domyślny układ bez nakładania")
    sstv.replyText = "73 TNX"
    check(!sstv.overlayFrames[.text]!.intersects(sstv.overlayFrames[.call]!) && !sstv.overlayFrames[.text]!.intersects(sstv.overlayFrames[.report]!), "dodatkowy tekst nad moim znakiem")
    check(sstv.overlayFrames.values.allSatisfy { full.contains($0) }, "wszystko w obrazie")
    sstv.logChanged(call: "HF5PX", report: "575")
    check(sstv.replyCall == "HF5PX" && sstv.replyReport == "575", "zmiana w dzienniku trafia do odpowiedzi")
    sstv.logChanged(call: "", report: "")
    check(sstv.replyCall == "HF5PX" && sstv.replyReport == "575", "zapis QSO i wyczyszczenie dziennika nie zmienia odpowiedzi")
    sstv.rxImage = CGImage(width: 320, height: 256, id: 43)
    check(sstv.replyImage?.id == 42, "następny odebrany obraz nie podmienia miniaturki")
    sstv.overlayLayout[.thumbnail].size = 0.5
    let reply = sstv.overlayLayout
    sstv.endReply()
    check(sstv.overlayLayout == normal && sstv.overlayElements == [.text, .call], "koniec odpowiedzi przywraca zwykły układ i tekst")
    sstv.replyToReceived()
    check(sstv.overlayLayout == reply && sstv.replyCall.isEmpty && sstv.replyReport == "595" && sstv.replyText.isEmpty, "nowa odpowiedź: zapamiętany układ, bez poprzedniego znaku")
    sstv.reply(toFile: URL(fileURLWithPath: "/x/a.png"))
    check(sstv.replyImage?.id == 77, "odpowiedź z galerii")
    sstv.reply(toFile: URL(fileURLWithPath: "/x/a.txt"))
    check(sstv.replyImage?.id == 77 && sstv.txMessage != nil, "nieczytelny plik: komunikat")
    sstv.replyCall = String(repeating: "W", count: 60)
    check(full.contains(sstv.overlayFrames[.report]!), "bardzo długi znak zmniejszony do obrazu")

    let again = SSTVManager()
    check(again.overlayLayout == normal, "układ pamiętany po ponownym uruchomieniu")
    again.resetOverlay()
    check(again.overlayLayout.isDefault && SSTVManager().overlayLayout.isDefault, "przywrócenie układu")
}
MainActor.assumeIsolated { program() }

print("  \(passed) OK, \(failed) błędów")
exit(failed == 0 ? 0 : 1)
