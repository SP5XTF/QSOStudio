import Foundation

/// Kiedy tabelę dziennika zbudować od nowa, zamiast dopisywać wiersze do istniejącej.
///
/// Znak w formularzu (także wpisany przez FT8) zawęża dziennik do łączności z tą stacją, a po zapisie QSO wraca cały
/// dziennik. Table dodawała wtedy wszystkie brakujące wiersze naraz i dla każdego od razu tworzyła widoki komórek, żeby
/// zmierzyć jego wysokość - przy kilku tysiącach łączności okno stało. Nowa tabela tworzy tylko widoczne wiersze.
enum LogTableRebuild {
    /// Tyle nowych wierszy tabela dodaje jeszcze bez zauważalnej zwłoki (zapis QSO, mały import).
    static let maxInserted = 50

    static func needed<ID: Hashable>(old: [ID], new: [ID]) -> Bool {
        let known = Set(old)
        var inserted = 0
        for id in new where !known.contains(id) {
            inserted += 1
            if inserted > maxInserted { return true }
        }
        return false
    }
}

/// Domyślny okres dziennika (30 dni) skraca tylko zwykłą listę. Gdy użytkownik sam nie wybrał okresu, szukanie znaku -
/// także wpisanego w formularzu albo przez FT8 - obejmuje cały dziennik, żeby wcześniejsze łączności nie znikały.
enum LogDefaultPeriod {
    static func searchesWholeLog(chosen: Bool, query: String) -> Bool { !chosen && !query.isEmpty }

    /// Początek okresu; nil - cały dziennik. Gdy z ostatnich 30 dni nie ma nic, domyślnie widać wszystko
    /// (pusta lista wyglądałaby jak utracony dziennik).
    static func since<S: Sequence>(_ since: Date?, chosen: Bool, starts: S) -> Date? where S.Element == Date {
        guard let since, !chosen else { return since }
        return starts.contains { $0 >= since } ? since : nil
    }
}
