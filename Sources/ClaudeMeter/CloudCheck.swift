import Foundation

// `--cloud-check --detail`: the sessions list row by row, for checking the feed against what Anthropic
// lists (Dec 9: "is every session I work in being read, and booked at its cost?"). GET only, the sign-in in
// memory, nothing written: cloud.json is only read.
extension CloudSessions {
    /// A row as the list gave it, with the fields the feed doesn't keep.
    private struct Raw {
        var id: String
        var json: [String: Any]
        /// The listings that returned it ("default", or the tag asked for).
        var listings: [String] = []

        var meta: [String: Any] { json["external_metadata"] as? [String: Any] ?? [:] }
        var usage: [String: Any] { meta["usage"] as? [String: Any] ?? [:] }
        var context: [String: Any] { json["session_context"] as? [String: Any] ?? [:] }
        var tags: [String] { ((json["tags"] as? [Any])?.compactMap { $0 as? String } ?? []).sorted() }
        var cost: Double? { (usage["cost_usd"] as? NSNumber)?.doubleValue }
        var origin: String { (json["origin"] as? String) ?? (meta["origin"] as? String) ?? (context["origin"] as? String) ?? "-" }
        /// The tags that say what a row is; the `config:` ones (dozens, a version stamp among them) only say how it was set up.
        var kind: String { "\(origin) [\(tags.filter { !$0.hasPrefix("config:") }.joined(separator: ","))] \(json["environment_kind"] as? String ?? "-")" }
        var title: String { (json["title"] as? String ?? "Untitled").prefix(44).description }
        var parent: String? { (json["parent_session_id"] as? String) ?? (meta["parent_session_id"] as? String) }
        func date(_ key: String) -> Date? { (json[key] as? String).flatMap { JSONCoding.parseDate($0) } }
    }

    /// One listing paged to its end, raw. Nil when its first page didn't answer (a sign-out, a 429); a later
    /// page failing keeps the rows so far and says so.
    private static func page(_ query: [URLQueryItem], pages: inout Int) async -> [[String: Any]]? {
        var rows: [[String: Any]] = []
        var after: String?
        while pages < 200 {
            var q = query.contains { $0.name == "limit" } ? query : [URLQueryItem(name: "limit", value: String(pageSize))] + query
            if let after { q.append(URLQueryItem(name: "after_id", value: after)) }
            guard case .success(let json) = await fetch(q) else {
                if rows.isEmpty { return nil }
                print("   (a page didn't answer after \(rows.count) rows: this listing is cut short)")
                return rows
            }
            pages += 1
            let data = (json["data"] as? [Any])?.compactMap { $0 as? [String: Any] } ?? []
            rows += data
            let last = (json["last_id"] as? String) ?? (data.last?["id"] as? String)
            guard json["has_more"] as? Bool == true, !data.isEmpty, let last, last != after else { break }
            after = last
        }
        return rows
    }

    static func detail(queries: [String], ids: [String]) -> Int32 {
        let done = DispatchSemaphore(value: 0)
        final class Box: @unchecked Sendable { var code: Int32 = 1 }
        let box = Box()
        Task.detached {
            box.code = await runDetail(queries: queries, ids: ids)
            done.signal()
        }
        return done.wait(timeout: .now() + 300) == .success ? box.code : 1
    }

    private static func runDetail(queries: [String], ids: [String]) async -> Int32 {
        let now = Date()
        var asked: [(name: String, query: [URLQueryItem])] = listings.map { tags in
            (tags.first ?? "default", tags.map { URLQueryItem(name: "tags", value: $0) })
        }
        for query in queries {
            let items = query.split(separator: "&").map { pair -> URLQueryItem in
                let kv = pair.split(separator: "=", maxSplits: 1).map(String.init)
                return URLQueryItem(name: kv[0], value: kv.count > 1 ? kv[1] : nil)
            }
            asked.append(("--query " + query, items))
        }
        var found: [String: Raw] = [:]
        var order: [String] = []
        for (name, items) in asked {
            var pages = 0
            guard let rows = await page(items, pages: &pages) else {
                print("\(name): no answer (signed out, rate limited or refused)")
                if !name.hasPrefix("--query") { return 1 }
                continue
            }
            var fresh = 0
            for r in rows {
                guard let id = r["id"] as? String else { continue }
                if found[id] == nil {
                    found[id] = Raw(id: id, json: r)
                    order.append(id)
                    fresh += 1
                }
                found[id]?.listings.append(name)
            }
            print("\(name): \(rows.count) rows in \(pages) page\(pages == 1 ? "" : "s"), \(fresh) not in a listing before it")
            if name.hasPrefix("--query"), fresh > 0 {
                for r in rows.prefix(400) {
                    guard let id = r["id"] as? String, let raw = found[id], raw.listings == [name] else { continue }
                    print("    new: \(raw.cost.map { String(format: "$%.2f", $0) } ?? "no cost")  \(raw.title)  \(raw.kind)  \(raw.json["session_status"] as? String ?? "-")  made \((raw.json["created_at"] as? String ?? "-").prefix(10))")
                }
            }
        }
        let rows = order.compactMap { found[$0] }
        guard !rows.isEmpty else { return 1 }
        func dollars(_ v: Double) -> String { String(format: "$%.2f", v) }
        func keys(_ pick: (Raw) -> [String: Any]) -> String { Set(rows.flatMap { pick($0).keys }).sorted().joined(separator: ", ") }
        print("\nrow fields: \(keys { $0.json })")
        print("external_metadata: \(keys { $0.meta })")
        print("usage: \(keys { $0.usage })")
        print("session_context: \(keys { $0.context })")
        // Any plain field with a handful of values (a status, an archived flag) says how rows differ.
        for key in Set(rows.flatMap { $0.json.keys }).sorted() {
            var tally: [String: Int] = [:]
            for r in rows {
                switch r.json[key] {
                case let s as String: tally[s, default: 0] += 1
                case let n as NSNumber: tally[n.stringValue, default: 0] += 1
                case nil: tally["(none)", default: 0] += 1
                default: tally["(object)", default: 0] += 1
                }
            }
            if tally.count > 1, tally.count <= 8, !tally.keys.contains(where: { $0.count > 40 }) {
                print("\(key): " + tally.sorted { $0.value > $1.value }.map { "\($0.key) \($0.value)" }.joined(separator: ", "))
            }
        }

        let bridged = bridgedSessionIDs()
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        func local(_ r: Raw) -> Bool {
            isLocal(id: r.id, tags: r.tags, cwd: (r.context["cwd"] as? String).flatMap { $0.isEmpty ? nil : $0 }, bridged: bridged, home: home)
        }
        let begin = weekBegin(StateStore().state, now: now)
        print("\nkinds (origin [tags]): rows, with a cost, whole cost, treated as this Mac's, made in the last 21 days, updated this week")
        var kinds: [String: (n: Int, costed: Int, cost: Double, local: Int, recent: Int, week: Int)] = [:]
        for r in rows {
            var k = kinds[r.kind] ?? (0, 0, 0, 0, 0, 0)
            k.n += 1
            if let c = r.cost { k.costed += 1; k.cost += c }
            if local(r) { k.local += 1 }
            if let made = r.date("created_at"), now.timeIntervalSince(made) < 21 * 86400 { k.recent += 1 }
            if let moved = r.date("updated_at"), moved >= begin { k.week += 1 }
            kinds[r.kind] = k
        }
        for (kind, k) in kinds.sorted(by: { $0.value.n > $1.value.n }) {
            print("  \(kind): \(k.n), \(k.costed), \(dollars(k.cost)), \(k.local), \(k.recent), \(k.week)")
        }

        // Rows without a cost: could their tokens be priced instead?
        let bare = rows.filter { $0.cost == nil }
        let withTokens = bare.filter { r in r.usage.contains { $0.key.contains("token") && (($0.value as? NSNumber)?.doubleValue ?? 0) > 0 } }
        print("\nno cost_usd: \(bare.count) rows (\(withTokens.count) carry token counts; \(bare.filter(local).count) are this Mac's Remote Control)")
        let lost = rows.filter { local($0) && ($0.cost ?? 0) > 0 }
        print("treated as this Mac's yet carrying a cost (not counted as cloud): \(lost.count), \(dollars(lost.reduce(0) { $0 + ($1.cost ?? 0) }))")
        for r in lost.prefix(8) { print("  \(dollars(r.cost ?? 0))  \(r.title)  \(r.kind)  cwd \((r.context["cwd"] as? String) ?? "-")") }
        let listed = Set(rows.map(\.id))
        let orphans = rows.filter { r in r.parent.map { !listed.contains($0) } ?? false }
        print("rows whose parent no listing returned: \(orphans.count)" + (orphans.isEmpty ? "" : " (parents: \(Set(orphans.compactMap(\.parent)).count))"))

        // Against cloud.json: what the feed has booked for each row.
        if let store = load() {
            var unknown: [Raw] = [], low: [(Raw, Double)] = [], fell: [(Raw, Double)] = []
            for r in rows where !local(r) {
                guard let cost = r.cost else { continue }
                guard let held = store.sessions[r.id] else {
                    if cost > 0 { unknown.append(r) }
                    continue
                }
                if cost > held.cost + 0.005 { low.append((r, cost - held.cost)) }
                if cost < held.cost - 0.005 { fell.append((r, held.cost - cost)) }
            }
            func inWeek(_ r: Raw) -> Bool { r.date("updated_at").map { $0 >= begin } ?? false }
            let day = Calendar.current.startOfDay(for: now)
            func today(_ r: Raw) -> Bool { r.date("updated_at").map { $0 >= day } ?? false }
            print("\nagainst cloud.json (read \(store.readAt.map { "\(Int(now.timeIntervalSince($0) / 60))m ago" } ?? "never")):")
            print("  listed with a cost, not in cloud.json: \(unknown.count), \(dollars(unknown.reduce(0) { $0 + ($1.cost ?? 0) })) whole "
                  + "(\(unknown.filter(inWeek).count) updated this week, \(unknown.filter(today).count) today)")
            for r in unknown.sorted(by: { ($0.cost ?? 0) > ($1.cost ?? 0) }).prefix(8) { print("    \(dollars(r.cost ?? 0))  \(r.title)  \(r.kind)") }
            print("  booked below the list's cost: \(low.count), \(dollars(low.reduce(0) { $0 + $1.1 })) not yet booked "
                  + "(\(dollars(low.filter { inWeek($0.0) }.reduce(0) { $0 + $1.1 })) on rows updated this week, "
                  + "\(dollars(low.filter { today($0.0) }.reduce(0) { $0 + $1.1 })) today)")
            for (r, d) in low.sorted(by: { $0.1 > $1.1 }).prefix(8) { print("    +\(dollars(d))  \(r.title)") }
            print("  list's cost below what was booked (a cost that fell): \(fell.count), \(dollars(fell.reduce(0) { $0 + $1.1 }))")
            for (r, d) in fell.sorted(by: { $0.1 > $1.1 }).prefix(8) { print("    -\(dollars(d))  \(r.title)  \(r.kind)") }
            let gone = store.sessions.values.filter { !listed.contains($0.id) }
            print("  in cloud.json, no longer listed: \(gone.count), \(dollars(gone.reduce(0) { $0 + $1.cost })) whole "
                  + "(\(gone.filter { ($0.updatedAt ?? .distantPast) >= begin }.count) updated this week)")
            let week = store.spent(from: begin, to: now), dayCost = store.spent(from: day, to: now)
            print("  cloud.json books this week \(dollars(week.total)), today \(dollars(dayCost.total))")
        }
        for id in ids {
            guard let r = found[id] else { print("\n\(id): in no listing read"); continue }
            print("\n\(id): \(r.title)\n  listings \(r.listings.joined(separator: ", ")); \(r.kind); cost \(r.cost.map(dollars) ?? "none"); "
                  + "parent \(r.parent ?? "none")\(r.parent.map { listed.contains($0) ? " (listed)" : " (not listed)" } ?? ""); "
                  + "this Mac's: \(local(r)); cloud.json \(load()?.sessions[id].map { dollars($0.cost) } ?? "not known")")
        }
        return 0
    }
}
