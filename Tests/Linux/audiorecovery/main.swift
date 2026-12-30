import Foundation

// Ponowne uruchamianie dźwięku: przerwy między próbami, uśpienie i wybudzenie Maca.
var passed = 0, failed = 0
func check(_ ok: Bool, _ name: String) {
    if ok { passed += 1; print("  ✓ \(name)") } else { failed += 1; print("  ✗ \(name)") }
}

var p = AudioRecoveryPolicy()
check(p.allows(now: 0), "pierwsza próba od razu")
p.attempted(started: 100, ended: 100.3)
check(!p.allows(now: 110) && p.allows(now: 110.4), "po szybkiej próbie 10 s przerwy (jak dotąd)")
p.attempted(started: 200, ended: 219)
check(!p.allows(now: 408) && p.allows(now: 409), "po próbie 19 s przerwa 190 s")
check(AudioRecoveryPolicy.pause(afterAttemptLasting: 500) == 300, "najdłuższa przerwa 5 minut")

p.skipped()
check(p.missed, "odrzucone zgłoszenie jest zapamiętane")
p.willSleep()
check(!p.allows(now: 100_000), "przy uśpionym Macu bez prób")
p.didWake()
check(p.allows(now: 220), "po wybudzeniu próba od razu, mimo trwającej przerwy")
check(p.missed, "zgłoszenie sprzed uśpienia czeka na wybudzenie")
p.attempted(started: 220, ended: 220.2)
check(!p.missed, "próba kasuje zaległe zgłoszenie")

// raport z 30.12: próby po ok. 19 s, zgłoszenia co 5 s przez godzinę
var q = AudioRecoveryPolicy(), now = 0.0, blocked = 0.0
while now < 3600 {
    if q.allows(now: now) { q.attempted(started: now, ended: now + 19); now += 19; blocked += 19 }
    now += 5
}
check(blocked / 3600 < 0.12, "okno stoi poniżej 12% czasu zamiast ok. 95%")

print("Testy ponownego uruchamiania dźwięku: \(passed) OK, \(failed) błędów")
exit(failed == 0 ? 0 : 1)
