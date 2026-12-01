import Foundation

/// Wzorce licznika: dni tygodnia, weekend, a z plików „czynniki-dnia” (Dziennik talerza, Rytm Snu, Forma – przez Koofr)
/// dni z kawą, alkoholem, późną kolacją, krótkim snem, treningiem. Tylko wyraźne różnice (≥ 30%) przy dość wielu dniach.
enum Patterns {
    struct Factor {
        let label: String, source: String, shift: Int
        let test: ([String: Double]) -> Bool?
    }

    static let factors: [Factor] = [
        Factor(label: "dni z kawą", source: "dziennik-talerza", shift: 0) { r in r["coffee"].map { $0 >= 1 } },
        Factor(label: "dni z 3+ kawami", source: "dziennik-talerza", shift: 0) { r in r["coffee"].map { $0 >= 3 } },
        Factor(label: "dni z alkoholem", source: "dziennik-talerza", shift: 0) { r in r["alcohol"].map { $0 >= 1 } },
        Factor(label: "dzień po alkoholu", source: "dziennik-talerza", shift: -1) { r in r["alcohol"].map { $0 >= 1 } },
        Factor(label: "późna kolacja (po 21)", source: "dziennik-talerza", shift: 0) { r in r["last_meal_h"].map { $0 >= 21 } },
        Factor(label: "duży posiłek (900+ kcal)", source: "dziennik-talerza", shift: 0) { r in r["big_meal_kcal"].map { $0 >= 900 } },
        Factor(label: "po krótkim śnie (< 6 h)", source: "rytm-snu", shift: 0) { r in r["sleep_min"].map { $0 < 360 } },
        Factor(label: "dni z treningiem", source: "forma", shift: 0) { r in r["train_min"].map { $0 >= 10 } },
    ]

    static var dir: URL {
        let d = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("wymiana")
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }

    static func save(_ name: String, _ data: Data) throws {
        guard !name.contains("/"), !name.contains("..") else { return }
        try data.write(to: dir.appendingPathComponent(name + ".json"), options: .atomic)
    }

    /// Źródło → data (RRRR-MM-DD) → wartości.
    static func load() -> [String: [String: [String: Double]]] {
        var out: [String: [String: [String: Double]]] = [:]
        let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        for f in files where f.pathExtension == "json" {
            guard let data = try? Data(contentsOf: f),
                  let j = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
                  j["format"] as? String == "czynniki-dnia", let days = j["days"] as? [[String: Any]] else { continue }
            var m: [String: [String: Double]] = [:]
            for d in days {
                guard let date = d["date"] as? String else { continue }
                var row: [String: Double] = [:]
                for (k, v) in d { if let n = v as? NSNumber, k != "date" { row[k] = n.doubleValue } }
                m[date] = row
            }
            out[j["source"] as? String ?? f.deletingPathExtension().lastPathComponent] = m
        }
        return out
    }

    private static let dayNames = [1: "niedziele", 2: "poniedziałki", 3: "wtorki", 4: "środy", 5: "czwartki", 6: "piątki", 7: "soboty"]

    private static func avg(_ x: [Double]) -> Double { x.isEmpty ? 0 : x.reduce(0, +) / Double(x.count) }

    static func describe(days: [Date], values: [Double], data: [String: [String: [String: Double]]]) -> [String] {
        let n = min(days.count, values.count)
        guard n >= 14 else { return [] }
        let all = avg(Array(values.prefix(n)))
        guard all > 0 else { return [] }
        var out: [String] = []
        var byDow: [Int: [Double]] = [:]
        for i in 0..<n { byDow[Fmt.cal.component(.weekday, from: days[i]), default: []].append(values[i]) }
        let dowAvg = byDow.filter { $0.value.count >= 2 }.mapValues(avg)
        if let mx = dowAvg.max(by: { $0.value < $1.value }), mx.value >= all * 1.3 {
            out.append("Najwięcej w \(dayNames[mx.key] ?? ""): średnio \(Fmt.num(mx.value)) (zwykle \(Fmt.num(all))).")
        }
        if let mn = dowAvg.min(by: { $0.value < $1.value }), mn.value <= all * 0.7 {
            out.append("Najmniej w \(dayNames[mn.key] ?? ""): średnio \(Fmt.num(mn.value)).")
        }
        let we = (0..<n).filter { [1, 7].contains(Fmt.cal.component(.weekday, from: days[$0])) }.map { values[$0] }
        let wd = (0..<n).filter { ![1, 7].contains(Fmt.cal.component(.weekday, from: days[$0])) }.map { values[$0] }
        if we.count >= 4 && wd.count >= 8 {
            let r = avg(we) / max(avg(wd), 0.01)
            if r >= 1.3 { out.append("W weekendy o \(Int(((r - 1) * 100).rounded()))% więcej niż w tygodniu.") }
            if r <= 0.77 { out.append("W weekendy o \(Int(((1 / r - 1) * 100).rounded()))% mniej niż w tygodniu.") }
        }
        for f in factors {
            guard let src = data[f.source] else { continue }
            var with: [Double] = [], without: [Double] = []
            for i in 0..<n {
                guard let row = src[Fmt.key(Fmt.addDays(days[i], f.shift))], let t = f.test(row) else { continue }
                if t { with.append(values[i]) } else { without.append(values[i]) }
            }
            guard with.count >= 3, without.count >= 3 else { continue }
            let a = avg(with), b = avg(without)
            let r = a / max(b, 0.01)
            let label = f.label.prefix(1).uppercased() + f.label.dropFirst()
            if r >= 1.3 { out.append("\(label): średnio \(Fmt.num(a)) wobec \(Fmt.num(b)) (\(with.count) dni).") }
            else if r <= 0.7 { out.append("\(label): mniej – \(Fmt.num(a)) wobec \(Fmt.num(b)) (\(with.count) dni).") }
        }
        return out
    }
}
