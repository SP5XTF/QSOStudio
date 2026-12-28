import Foundation

var passed = 0, failed = 0
func check(_ ok: Bool, _ name: String) { if ok { passed += 1 } else { failed += 1; print("✗ " + name) } }

func parsed(_ fields: String) -> QRZRecord? {
    let parser = QRZXMLParser()
    guard parser.parse(Data("<?xml version=\"1.0\"?><QRZDatabase><Callsign>\(fields)</Callsign><Session><Key>x</Key></Session></QRZDatabase>".utf8)) else { return nil }
    return QRZRecord(parser.callsign)
}
@MainActor func wait(_ done: () -> Bool) async {
    for _ in 0..<200 where !done() { try? await Task.sleep(nanoseconds: 5_000_000) }
}

@MainActor func run() async {
    CTYDatabase.shared.table = CTYTable(text: """
    Poland:                   15:  28:  EU:   52.28:   -18.67:    -1.0:  SP:
        3Z,HF,SN,SO,SP,SQ,SR;
    Aruba:                    09:  11:  SA:   12.53:    69.98:     4.0:  P4:
        P4;
    United States:            05:  08:  NA:   37.53:    91.67:     5.0:  K:
        AA,K,N,W;
    """)
    let qrz = QRZClient(), geocoder = TownGeocoder.shared
    geocoder.towns = ["Warszawa, Poland": .init(latitude: 52.23, longitude: 21.01), "Lodz, Poland": .init(latitude: 51.76, longitude: 19.46)]
    // tak odpowiada QRZ bez subskrypcji XML: bez grid, lat i lon
    qrz.answers = [
        "SP5AZ": .found(parsed("<call>SP5AZ</call><addr2>Warszawa</addr2><country>Poland</country>")!),
        "SP7RS": .found(parsed("<call>SP7RS</call><addr2>Lodz</addr2><country>Poland</country>")!),
        "SP5A": .found(parsed("<call>SP5A</call><country>Poland</country>")!),
        "SP1GRD": .found(parsed("<call>SP1GRD</call><addr2>Warszawa</addr2><country>Poland</country><grid>JO73GK</grid>")!),
        "SP1DXC": .found(parsed("<call>SP1DXC</call><country>Poland</country><lat>52.0</lat><lon>19.0</lon><geoloc>dxcc</geoloc>")!),
        "SP1USR": .found(parsed("<call>SP1USR</call><country>Poland</country><lat>53.4</lat><lon>14.5</lon><geoloc>user</geoloc>")!),
        "WE9V": .found(parsed("<call>WE9V</call><addr2>Warszawa</addr2><country>Poland</country>")!),
        "SP0ERR": .failed("Username/password incorrect")
    ]
    let lookup = CallLookup(locatesTown: true)
    func show(_ call: String, hint: String? = nil) async -> StationPosition? {
        lookup.request(call, using: qrz, gridHint: hint)
        await wait { lookup.phase != .loading && !lookup.locating }
        return lookup.position
    }

    let a = await show("SP5AZ"), b = await show("SP7RS")
    check(a?.source == .town("Warszawa") && b?.source == .town("Lodz"), "miejscowość z QRZ")
    let home = Geo.coordinate(fromGrid: "KO00AA")!
    if let a, let b {
        check(abs(Geo.distanceKm(home, a.coordinate) - Geo.distanceKm(home, b.coordinate)) > 20, "różne stacje - różny dystans")
    }
    check(b?.isExact == false && b?.isCountryCenter == false && b?.note?.contains("Lodz") == true, "dopisek miejscowości")
    check(lookup.coordinate == nil && lookup.grid.isEmpty, "przybliżone położenie nie udaje lokatora stacji")

    let c = await show("SP5A")
    check(c?.source == .country("Poland") && c?.isCountryCenter == true, "bez miejscowości - środek kraju")
    check(c.map { abs($0.coordinate.longitude - 18.67) < 0.01 } == true, "środek kraju na wschód od Greenwich")
    check(c?.note?.contains("środka kraju") == true, "dopisek środka kraju")
    check(lookup.town == nil, "miejscowość poprzedniej stacji skasowana")

    geocoder.queries = []
    let d = await show("SP1GRD")
    check(d?.isExact == true && d?.note == nil, "lokator z QRZ - dokładne, bez dopisku")
    let e = await show("SP5AZ", hint: "KO02MG")
    check(e?.isExact == true, "lokator z dziennika przed miejscowością")
    check(geocoder.queries.isEmpty, "z lokatorem nie pytamy map o miejscowość")

    let dx = await show("SP1DXC"), user = await show("SP1USR")
    check(dx?.isCountryCenter == true, "geoloc=dxcc to środek kraju, nie położenie stacji")
    check(user?.isExact == true, "geoloc=user - położenie stacji")

    geocoder.queries = []
    let away = await show("P4/WE9V")
    check(away?.source == .country("Aruba") && geocoder.queries.isEmpty, "P4/WE9V: Aruba, nie miejscowość z domowego adresu")

    let err = await show("SP0ERR"), missing = await show("SP9NIL")
    check(err?.isCountryCenter == true && missing?.isCountryCenter == true, "błąd i nieznany znak - środek kraju")

    // w czasie szukania: formularz ma już dane, a mapa nie skacze do środka kraju
    geocoder.delay = 150_000_000
    lookup.request("SP5AZ", using: qrz)
    await wait { lookup.record != nil }
    check(lookup.record != nil && lookup.locating && lookup.position == nil, "dane od razu, mapa czeka na miejscowość")
    lookup.request("SP5A", using: qrz)                         // zmiana znaku w trakcie szukania
    await wait { lookup.phase == .found && !lookup.locating }
    try? await Task.sleep(nanoseconds: 250_000_000)
    check(lookup.call == "SP5A" && lookup.town == nil, "spóźniony wynik poprzedniego znaku pominięty")
    geocoder.delay = 0
    lookup.clear()
    check(lookup.position == nil, "po wyczyszczeniu brak położenia")

    let plain = CallLookup()
    geocoder.queries = []
    plain.request("SP5AZ", using: qrz)
    await wait { plain.phase == .found && !plain.locating }
    check(geocoder.queries.isEmpty, "formularze bez mapy nie pytają o miejscowość")

    check(StationPosition.townQuery(city: " Lodz ", state: "", country: "Poland") == "Lodz, Poland", "zapytanie: miejscowość i kraj")
    check(StationPosition.townQuery(city: "Newington", state: "CT", country: "United States") == "Newington, CT, United States", "zapytanie ze stanem")
    check(StationPosition.townQuery(city: "00-950", state: "", country: "Poland") == nil, "sam kod pocztowy - bez zapytania")
    check(StationPosition.townQuery(city: "Lodz", state: "", country: "") == nil, "bez kraju - bez zapytania")

    let known = ["", "KO02", "JO91aa", "KO02ke"]
    check(StationPosition.refinedGrid("KO02", known: known) == "KO02ke", "lokator z FT8 uściślony z innej łączności")
    check(StationPosition.refinedGrid("KO03", known: known) == "KO03", "inny kwadrat - bez zmiany")
    check(StationPosition.refinedGrid("KO02ab", known: known) == "KO02ab", "dokładny lokator zostaje")
    check(StationPosition.refinedGrid("", known: known).isEmpty, "brak lokatora zostaje brakiem")

    print("\nTesty: \(passed) OK, \(failed) błędów")
    exit(failed == 0 ? 0 : 1)
}
Task { @MainActor in await run() }
RunLoop.main.run()
