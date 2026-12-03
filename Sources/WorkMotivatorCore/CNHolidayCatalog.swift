import Foundation

/// Built-in Chinese holiday tables (2026–2027) and statutory lunar/fixed fallback (2028–2035).
public enum CNHolidayCatalog {
    public struct YearTable: Equatable, Sendable {
        public let off: [String: String]
        public let makeup: [String: String]

        public init(off: [String: String], makeup: [String: String]) {
            self.off = off
            self.makeup = makeup
        }
    }

    private static let fixedStatutory: [String: String] = [
        "01-01": "元旦",
        "05-01": "劳动节",
        "05-02": "劳动节",
        "10-01": "国庆",
        "10-02": "国庆",
        "10-03": "国庆"
    ]

    private static let statutoryLunar: [String: String] = {
        var map: [String: String] = [:]
        let entries: [(String, [String])] = [
            // 2028
            ("春节", ["2028-01-25", "2028-01-26", "2028-01-27", "2028-01-28"]),
            ("清明", ["2028-04-04"]),
            ("端午", ["2028-05-28"]),
            ("中秋", ["2028-10-03"]),
            // 2029
            ("春节", ["2029-02-12", "2029-02-13", "2029-02-14", "2029-02-15"]),
            ("清明", ["2029-04-04"]),
            ("端午", ["2029-06-16"]),
            ("中秋", ["2029-09-22"]),
            // 2030
            ("春节", ["2030-02-02", "2030-02-03", "2030-02-04", "2030-02-05"]),
            ("清明", ["2030-04-05"]),
            ("端午", ["2030-06-05"]),
            ("中秋", ["2030-09-12"]),
            // 2031
            ("春节", ["2031-01-22", "2031-01-23", "2031-01-24", "2031-01-25"]),
            ("清明", ["2031-04-05"]),
            ("端午", ["2031-06-24"]),
            ("中秋", ["2031-10-01"]),
            // 2032
            ("春节", ["2032-02-10", "2032-02-11", "2032-02-12", "2032-02-13"]),
            ("清明", ["2032-04-04"]),
            ("端午", ["2032-06-12"]),
            ("中秋", ["2032-09-19"]),
            // 2033
            ("春节", ["2033-01-30", "2033-01-31", "2033-02-01", "2033-02-02"]),
            ("清明", ["2033-04-04"]),
            ("端午", ["2033-06-01"]),
            ("中秋", ["2033-09-08"]),
            // 2034
            ("春节", ["2034-02-18", "2034-02-19", "2034-02-20", "2034-02-21"]),
            ("清明", ["2034-04-05"]),
            ("端午", ["2034-06-20"]),
            ("中秋", ["2034-09-27"]),
            // 2035
            ("春节", ["2035-02-07", "2035-02-08", "2035-02-09", "2035-02-10"]),
            ("清明", ["2035-04-05"]),
            ("端午", ["2035-06-10"]),
            ("中秋", ["2035-09-16"])
        ]
        for (name, keys) in entries {
            for key in keys {
                map[key] = name
            }
        }
        return map
    }()

    public static let tables: [Int: YearTable] = [
        2026: buildTable(
            year: 2026,
            offRanges: [
                ("元旦", (1, 1), (1, 3)),
                ("春节", (2, 15), (2, 23)),
                ("清明", (4, 4), (4, 6)),
                ("劳动节", (5, 1), (5, 5)),
                ("端午", (6, 19), (6, 21)),
                ("中秋", (9, 25), (9, 27)),
                ("国庆", (10, 1), (10, 7))
            ],
            makeupDays: [
                ("元旦", 1, 4),
                ("春节", 2, 14),
                ("春节", 2, 28),
                ("劳动节", 5, 9),
                ("国庆", 9, 20),
                ("国庆", 10, 10)
            ]
        ),
        2027: buildTable(
            year: 2027,
            offRanges: [
                ("元旦", (1, 1), (1, 3)),
                ("春节", (2, 5), (2, 13)),
                ("清明", (4, 3), (4, 5)),
                ("劳动节", (5, 1), (5, 5)),
                ("端午", (6, 9), (6, 9)),
                ("中秋", (9, 15), (9, 15)),
                ("国庆", (10, 1), (10, 7))
            ],
            makeupDays: [
                ("春节", 1, 31),
                ("春节", 2, 14),
                ("劳动节", 5, 8),
                ("国庆", 9, 26),
                ("国庆", 10, 9)
            ]
        )
    ]

    public static func hasTable(for year: Int) -> Bool {
        tables[year] != nil
    }

    public static func fallbackHolidayName(year: Int, month: Int, day: Int, key: String) -> String? {
        guard year >= 2025 else { return nil }
        let md = String(format: "%02d-%02d", month, day)
        return fixedStatutory[md] ?? statutoryLunar[key]
    }

    private static func buildTable(
        year: Int,
        offRanges: [(String, (Int, Int), (Int, Int))],
        makeupDays: [(String, Int, Int)]
    ) -> YearTable {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        var off: [String: String] = [:]
        var makeup: [String: String] = [:]

        for (name, from, to) in offRanges {
            let comps = DateComponents(year: year, month: from.0, day: from.1)
            let endComps = DateComponents(year: year, month: to.0, day: to.1)
            guard var cur = cal.date(from: comps),
                  let end = cal.date(from: endComps) else { continue }
            while cur <= end {
                let c = cal.dateComponents([.year, .month, .day], from: cur)
                if let y = c.year, let m = c.month, let d = c.day {
                    off[String(format: "%04d-%02d-%02d", y, m, d)] = name
                }
                guard let next = cal.date(byAdding: .day, value: 1, to: cur) else { break }
                cur = next
            }
        }

        for (name, m, d) in makeupDays {
            makeup[String(format: "%04d-%02d-%02d", year, m, d)] = name
        }

        return YearTable(off: off, makeup: makeup)
    }
}
