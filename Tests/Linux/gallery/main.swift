import Foundation

// Galeria SSTV: podpisy miniaturek i kolejność (SSTVGallery.swift, prawdziwy kod programu).
var passed = 0, failed = 0
func check(_ ok: Bool, _ name: String) {
    if ok { passed += 1 } else { failed += 1; print("  ✗ \(name)") }
}

let full = SSTVGalleryItem(fileName: "2026-12-29_211103UTC_ScottieS1_144.500MHz.png")
check(full.title == "2026-12-29 21:11", "data i godzina")
check(full.detail == "ScottieS1 · 144.500 MHz", "tryb i częstotliwość")
let noRadio = SSTVGalleryItem(fileName: "2026-12-29_090501UTC_PD120.png")
check(noRadio.title == "2026-12-29 09:05" && noRadio.detail == "PD120", "zapis bez radia - sam tryb")
let other = SSTVGalleryItem(fileName: "moj_obraz.v2.png")
check(other.title == "moj_obraz.v2" && other.detail.isEmpty, "inna nazwa pliku zostaje bez zmian")
check(SSTVGalleryItem(fileName: "2026-12-29_kopia.png").title == "2026-12-29_kopia", "sama data to za mało")
check(SSTVGalleryItem(fileName: ".png").detail.isEmpty, "pusta nazwa")

let files = ["2026-12-28_100000UTC_PD90.png", "a.txt", "2026-12-29_211103UTC_PD90.PNG", "2026-12-29_080000UTC_PD90.png"]
    .map { URL(fileURLWithPath: "/x/" + $0) }
let sorted = SSTVGalleryItem.newestFirst(files).map(\.lastPathComponent)
check(sorted == ["2026-12-29_211103UTC_PD90.PNG", "2026-12-29_080000UTC_PD90.png", "2026-12-28_100000UTC_PD90.png"], "od najnowszego, tylko PNG")
let many = (0..<45).map { URL(fileURLWithPath: String(format: "/x/2026-12-01_1200%02dUTC_PD90.png", $0)) }
check(SSTVGalleryItem.newestFirst(many).count == 45, "bez limitu 30 obrazów")

print("  \(passed) OK, \(failed) błędów")
exit(failed == 0 ? 0 : 1)
