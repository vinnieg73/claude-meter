import Foundation

/// `ClaudeMeter --replay`: steps the real meter code through this Mac's history log and
/// transcripts with a moving clock, from a blank state (calibration is learned along the way),
/// and checks what has to hold. Reads, never writes. Exits non-zero on any failure.
///
/// 1. Window openings: after each reset, the meter's estimate of the next window's reset
///    matches the real one (from the history log) within a minute, or is one 10-minute slot late
///    when the first message was logged within a minute of a mark (the logs can't tell which).
/// 2. Probe gate: between a reset and the next message, a probe would not run (it would open
///    a window); right after that message it would. Also just after a reset whose next window was
///    opened away from this Mac.
/// 3. Alerts: none goes out twice for the same window.
/// 4. Accuracy: estimates made just before each exact reading are within the bar.
/// 5. Consistency: every threshold (Fable's too), cap warning (the week's, with no 5-hour limit) and runaway
///    the dropdown called for was alerted;
///    the early resets the meter recorded are the ones the readings show; the "This week" shares
///    never add up to more than the weekly card; History's windows don't overlap or peak above
///    their own readings.
/// 6. Synthetic: made-up early resets, lapsed windows and probe-gate edges the log may never hold,
///    how the cloud sessions list is read (every page of every listing), booked and counted, and (1.4)
///    Claude Code's sign-in: its end read, said ahead of time and at the end, and the Sign in again button
///    run with a stand-in for the command (the replay never starts a real sign-in).
/// The cloud sessions' spend comes from cloud.json's ledger, as the running app left it (read only).
/// Each reading is replayed with only the windows it measured, not ones carried over.
@MainActor
enum Replay {
    /// Typical (mean absolute) error allowed, in points.
    static let accuracyBar = (fiveHour: 1.5, weekly: 1.0)
    /// What a run has to cover to mean anything: a check that never ran (calibration broken, data
    /// gone) must fail, not pass with "no checks".
    /// Openings 6, was 8 until Oct 25: cloud and phone use opened 7 of the 8 days' 16 windows away from this Mac
    /// (which can't know those), leaving 7. The `skipped > checked` guard still catches broken calibration.
    static let minimum = (openings: 6, gate: 15, accuracy: 30)
    /// How far the estimated growth may be from the measured growth (1.00), as a fraction.
    static let growthBar = 0.12

    static func run() -> Int32 {
        let report = Meter().replay()
        report.lines.forEach { print($0) }
        guard report.failures.isEmpty else {
            report.failures.forEach { print("FAIL: \($0)") }
            return 1
        }
        print("PASS")
        return 0
    }
}

extension Meter {
    struct ReplayReport {
        var lines: [String] = []
        var failures: [String] = []
    }

    /// A reset the replay can check: when it happened, the first message after it, and when the
    /// window that message opened really reset.
    private struct Opening {
        let reset: Date
        let firstMessage: Date
        let realReset: Date
    }

    func replay() -> ReplayReport {
        var report = ReplayReport()
        quiet = true
        store.readOnly = true
        store.state = PersistedState()
        checkLimit = .max // the whole run's checks, not the last 200

        // Every logged turn, read once; at each step the meter is handed those up to its clock. The logs'
        // 8 days are counted back from the newest reading, not from today, so the same history gives the
        // same verdict whenever it's replayed.
        let index = LogIndex()
        let newest = HistoryLog.load().readings.map(\.at).max() ?? Date()
        index.clock = { newest }
        // Read from scratch, not from the app's cache: that holds only what the app's own 8 days
        // kept, and with the horizon counted back from an older reading it would leave a stretch
        // claimed as covered but never read.
        index.refresh()
        let all = index.turns
        coveredFrom = index.coveredFrom
        guard let firstTurn = all.first?.at else {
            report.failures.append("no Claude Code transcripts to replay")
            return report
        }
        // Only readings whose windows the logs cover, and of each only what it measured itself.
        let readings = HistoryLog.load().readings
            .filter { $0.at > firstTurn.addingTimeInterval(5 * 3600) }
            .sorted { $0.at < $1.at }
            .map(Self.measuredOnly)
        guard let start = readings.first?.at, let end = readings.last?.at, readings.count >= 2 else {
            report.failures.append("not enough history to replay (need 2+ exact readings within the logs)")
            return report
        }
        func upTo(_ t: Date) -> Int { // turns at or before t
            var low = 0, high = all.count
            while low < high {
                let mid = (low + high) / 2
                if all[mid].at <= t { low = mid + 1 } else { high = mid }
            }
            return low
        }

        // Each run of 5-hour windows in the history log, and the message that opened each.
        var resets: [Date] = []
        for r in readings {
            guard let w = r.fiveHour else { continue }
            if let last = resets.last, Window.same(last, w.resetsAt) { continue }
            resets.append(w.resetsAt)
        }
        var openings: [Opening] = []
        var openingsMoved = 0, openingsForeign = 0
        // Resets whose next window something away from this Mac opened, over a minute later: the gate must
        // still be shut just after the reset, with nothing logged here.
        var foreignResets: [Date] = []
        for (reset, next) in zip(resets, resets.dropFirst()) {
            let i = upTo(reset)
            guard i < all.count else { continue }
            let first = all[i].at
            let opened = next.addingTimeInterval(-5 * 3600)
            // Only when the next recorded window is the one this message opened.
            guard opened <= first, first < next else { continue }
            // Not one that began before the last one's reset: Anthropic moved that reset itself.
            if opened < reset.addingTimeInterval(-60) { openingsMoved += 1; continue }
            // Not one opened well before this Mac's message (claude.ai, the phone): it can't know.
            if first.timeIntervalSince(opened) > 660 {
                openingsForeign += 1
                if opened > reset.addingTimeInterval(60) { foreignResets.append(reset) }
                continue
            }
            openings.append(Opening(reset: reset, firstMessage: first, realReset: next))
        }
        /// What the meter knew at a reset: the last reading of the window that ended there.
        func lastBefore(_ reset: Date) -> ExactReading? {
            readings.last { $0.at <= reset && $0.fiveHour != nil }
        }

        // Early resets, read from the readings themselves (the same window measured lower than
        // before), for the meter's own record of them to be held against.
        // The statusline counts as `Meter.pick` takes it: for the same window only a climb (and none once
        // the window was reset early), but a later window from any source.
        var shown: [(at: Date, window: String)] = []
        var heldWindow: [String: Window] = [:]
        var heldRestarted: [String: Bool] = [:]
        for r in readings {
            let tap = r.source != "probe" // as `Meter.absorb` takes it: only the probe measures now
            for (name, w, span) in [("5h", r.fiveHour, 5 * 3600.0), ("week", r.weekly, 7 * 86400.0)] {
                guard let w else { continue }
                if let held = heldWindow[name] {
                    if w.resetsAt < held.resetsAt.addingTimeInterval(-900) { continue }
                    if Window.same(held.resetsAt, w.resetsAt) {
                        if tap {
                            if w.pct <= held.pct + 0.5 || heldRestarted[name] == true { continue }
                        } else {
                            // As `Meter.pick` reads it: a fall of more than a few points, or to nothing from a
                            // point or more, is a reset; a smaller one is an old number, and the higher stays held.
                            let toNothing = w.pct < 0.5 && held.pct >= 1
                            if w.pct < held.pct - Meter.restartDrop || toNothing {
                                shown.append((r.at, name))
                                heldRestarted[name] = true
                            } else if w.pct < held.pct - 0.5 {
                                continue
                            }
                        }
                    } else if w.resetsAt.addingTimeInterval(-span) < held.resetsAt.addingTimeInterval(-60) {
                        shown.append((r.at, name)) // a later window that began before the held one was due
                        heldRestarted[name] = true
                    } else {
                        heldRestarted[name] = false
                    }
                }
                heldWindow[name] = w
            }
        }
        // The clock: every 10 minutes, every reading, and the points each check looks at.
        var times = Set<Date>()
        var t = start
        while t <= end {
            times.insert(t)
            t.addTimeInterval(600)
        }
        readings.forEach { times.insert($0.at) }
        foreignResets.forEach { times.insert($0.addingTimeInterval(30)) }
        for o in openings {
            times.insert(o.reset.addingTimeInterval(30))
            times.insert(o.firstMessage.addingTimeInterval(30))
            times.insert(o.firstMessage.addingTimeInterval(60))
        }

        var alerts: [(at: Date, key: String)] = []
        // When Anthropic reset a window early, which re-arms its alerts.
        var restarts: [(at: Date, window: String)] = []
        let notifier = Notifier(store: store) { [unowned self] key in alerts.append((self.clock(), key)) }
        var gateChecks = 0, openingChecks = 0, openingSkipped = 0, openingSlotBefore = 0
        // Alerts the dropdown called for, and times its week shares added up to too much.
        var owed: [(kind: String, detail: String, resets: Date)] = []
        func owe(_ kind: String, _ detail: String, _ resets: Date) {
            guard !owed.contains(where: { $0.kind == kind && $0.detail == detail && Window.same($0.resets, resets) })
            else { return }
            owed.append((kind, detail, resets))
        }
        var shareBreaches: [(at: Date, shares: Double, week: Double, cap: Double)] = []
        var next = 0
        loaded = true
        // Cloud spend from cloud.json as the running app left it (read only), as a feed running all along would
        // have booked it: each entry whole once its time has passed, before that the part of its span gone by.
        // Without it, with most use in cloud sessions since Oct 25, the caps were learned from this Mac's spend
        // alone and the estimates, shares and growth failed on a meter that was fine.
        let ledger = (CloudSessions.load()?.ledger ?? []).sorted { $0.at < $1.at }
        for t in times.sorted() {
            clock = { t }
            turns = Array(all[..<upTo(t)])
            cloudSpend = ledger.compactMap { e in
                if e.at <= t { return e }
                let start = min(e.from, e.at)
                guard start < t else { return nil }
                var part = e
                part.cost = e.cost * t.timeIntervalSince(start) / e.at.timeIntervalSince(start)
                part.at = t
                return part
            }
            cloudKnown = !ledger.isEmpty
            while next < readings.count, readings[next].at <= t {
                let before = store.state.lastExact
                // The plan's 5-hour limit as the live meter had it (from usage reports the replay doesn't see):
                // gone from the first reading taken without one, back with the first that has a 5-hour window again.
                if readings[next].noFiveHourLimit == true {
                    if store.state.fiveHourGoneSince == nil {
                        store.state.fiveHourGoneSince = readings[next].at
                        store.state.lastExact?.fiveHour = nil
                    }
                } else if readings[next].fiveHour != nil {
                    store.state.fiveHourGoneSince = nil
                }
                absorb(readings[next])
                let after = store.state.lastExact
                // Only against a window the meter already held, as `shown` counts them: a week reset before the replay's span arrives
                // with that `restartedAt` on the span's first reading (Nov 10: the Oct 30 reset), and nothing in the span can show it.
                if before?.fiveHour != nil, let r = after?.fiveHour?.restartedAt, r != before?.fiveHour?.restartedAt {
                    restarts.append((t, "5h"))
                }
                if before?.weekly != nil, let r = after?.weekly?.restartedAt, r != before?.weekly?.restartedAt {
                    restarts.append((t, "week"))
                }
                next += 1
            }
            recompute()
            notifier.check(snapshot, now: t, post: true)

            // (A window nothing has measured for a while raises none: see WindowView.stale.)
            for w in [snapshot.fiveHour, snapshot.weekly].compactMap({ $0 }) where !w.idle && !w.stale {
                guard let r = w.resetsAt else { continue }
                for threshold in [80.0, 95.0] where w.pct.rounded() >= threshold { owe(w.title, "\(Int(threshold))", r) }
            }
            if let f = snapshot.fiveHour, let r = f.resetsAt {
                if !f.stale, let capAt = f.capAt, snapshot.capWarning != nil {
                    let lead = capAt.timeIntervalSince(t)
                    if lead > 0, lead <= 1800 { owe("pace", "0", r) }
                }
                for runaway in snapshot.runaways { owe("runaway:\(runaway.id)", "0", r) }
            }
            // With no 5-hour limit the week's cap warning is owed the same way, and the Fable limit's thresholds
            // whenever a reading of it is held (the history log carries one only as a per-model bucket).
            if snapshot.noFiveHourLimit, let w = snapshot.weekly, !w.stale, let capAt = w.capAt, snapshot.capWarning != nil,
               let r = w.resetsAt {
                let lead = capAt.timeIntervalSince(t)
                if lead > 0, lead <= 1800 { owe(Notifier.weekPace, "0", r) }
            }
            if let w = snapshot.fable?.limit, let r = w.resetsAt {
                for threshold in [80.0, 95.0] where w.pct.rounded() >= threshold { owe(Notifier.fable, "\(Int(threshold))", r) }
            }
            if let w = snapshot.weekly, !snapshot.weekShares.isEmpty {
                let shares = snapshot.weekShares.reduce(0) { $0 + $1.pct }
                if shares > w.pct + 3 { shareBreaches.append((t, shares, w.pct, store.state.calibration.capWeek ?? 0)) }
            }

            /// Just after a reset, with nothing logged since, the gate is shut. Judged from what the meter knew
            /// at the reset: a reading taken since then may be the old probe's (pre-0.8 it ran seconds after a
            /// reset and opened the window itself), and this code wouldn't have taken it.
            func gateShut(after reset: Date, next: String) {
                let held = store.state.lastExact
                store.state.lastExact = lastBefore(reset) ?? held
                let open = windowOpen(t)
                store.state.lastExact = held
                gateChecks += 1
                if open {
                    report.failures.append("probe would run at \(t) with no window open (reset \(reset), \(next))")
                }
            }
            for reset in foreignResets where t == reset.addingTimeInterval(30) {
                gateShut(after: reset, next: "next window opened away from this Mac")
            }
            for o in openings {
                if t == o.reset.addingTimeInterval(30), o.firstMessage > o.reset.addingTimeInterval(60) {
                    gateShut(after: o.reset, next: "next message \(o.firstMessage)")
                }
                if t == o.firstMessage.addingTimeInterval(30) {
                    // Also from the reset's side: a reading of the new window (usual since 0.9) would
                    // open the gate on its own and prove nothing about the walk from the reset.
                    let held = store.state.lastExact
                    store.state.lastExact = lastBefore(o.reset) ?? held
                    let open = windowOpen(t)
                    store.state.lastExact = held
                    gateChecks += 1
                    if !open {
                        report.failures.append("probe blocked at \(t), just after a message opened a window")
                    }
                }
                if t == o.firstMessage.addingTimeInterval(60) {
                    // The estimate made from what was known at the reset, before any reading of the
                    // new window: once one exists the meter shows the real reset, which proves nothing.
                    let held = store.state.lastExact
                    store.state.lastExact = lastBefore(o.reset) ?? held
                    let estimated = fiveHour(t)?.resetsAt
                    store.state.lastExact = held
                    guard let estimate = estimated else {
                        openingSkipped += 1 // not calibrated yet
                        continue
                    }
                    openingChecks += 1
                    // The rule the meter goes by: a window opens at its first message rounded down
                    // to 10 minutes. Held to it exactly, so the allowance below can't excuse it.
                    let rounded = Date(timeIntervalSince1970: (o.firstMessage.timeIntervalSince1970 / 600).rounded(.down) * 600)
                    if abs(estimate.timeIntervalSince(rounded.addingTimeInterval(5 * 3600))) > 60 {
                        report.failures.append("window opened by the message at \(o.firstMessage): estimated reset "
                                               + "\(estimate), not its first message rounded down plus 5 hours")
                    }
                    let off = estimate.timeIntervalSince(o.realReset)
                    // A line is written when the reply arrives, so a message logged within a minute
                    // of a 10-minute mark may have reached Anthropic before it, and opened the window
                    // in the slot before. The logs can't tell which (it has gone both ways); the probe
                    // a minute later reads the real reset.
                    let nearMark = o.firstMessage.timeIntervalSince1970.truncatingRemainder(dividingBy: 600) < 60
                    if nearMark, abs(off - 600) <= 60 {
                        openingSlotBefore += 1
                    } else if abs(off) > 60 {
                        report.failures.append("window opened by the message at \(o.firstMessage): "
                                               + "estimated reset \(estimate), real \(o.realReset)")
                    }
                }
            }
        }

        // Early resets: the ones the meter recorded are the ones the readings show.
        let recorded = restarts.map { "\($0.window)@\(Int($0.at.timeIntervalSince1970))" }.sorted()
        let expected = shown.map { "\($0.window)@\(Int($0.at.timeIntervalSince1970))" }.sorted()
        if recorded != expected {
            report.failures.append("early resets: the readings show \(expected.count) (\(expected.joined(separator: ", "))), "
                                   + "the meter recorded \(recorded.count) (\(recorded.joined(separator: ", ")))")
        }

        // Alerts: the same kind and threshold twice for one window is a duplicate, unless Anthropic
        // reset the window early in between, which re-arms them.
        func window(of kind: Substring) -> String? {
            kind == Meter.weeklyTitle || kind == Notifier.weekPace ? "week"
                : kind == Meter.fiveHourTitle || kind == "pace" ? "5h" : nil
        }
        var sent: [String: [(epoch: Double, at: Date)]] = [:]
        var duplicates = 0
        for a in alerts {
            let parts = a.key.split(separator: "|")
            guard parts.count == 3, let epoch = Double(parts[1]) else { continue }
            let kind = "\(parts[0])|\(parts[2])"
            let w = window(of: parts[0])
            if let prior = sent[kind, default: []].last(where: { abs($0.epoch - epoch) < 900 }),
               !shown.contains(where: { $0.window == w && $0.at > prior.at && $0.at <= a.at }) {
                duplicates += 1
                report.failures.append("alert \(a.key) sent twice (again at \(a.at))")
            }
            sent[kind, default: []].append((epoch, a.at))
        }
        // Every threshold alert has a reading behind it (give or take what an estimate can be off): a
        // card that climbed on this Mac's spend alone after Anthropic reset a window would alert on a
        // number nothing measured, as "weekly at 95%" did on Oct 7 when the highest reading was 87%.
        var unbacked = 0
        for a in alerts {
            let parts = a.key.split(separator: "|")
            guard parts.count == 3, let epoch = Double(parts[1]), let threshold = Double(parts[2]), threshold >= 50,
                  parts[0] == Meter.fiveHourTitle || parts[0] == Meter.weeklyTitle else { continue }
            // Readings up to the alert, and the few minutes after it the next reading takes: not one hours
            // later that happened to reach the threshold once real use caught up.
            let measured = readings.filter { $0.at <= a.at.addingTimeInterval(900) }
                .compactMap { parts[0] == Meter.fiveHourTitle ? $0.fiveHour : $0.weekly }
                .filter { Window.same($0.resetsAt, Date(timeIntervalSince1970: epoch)) }
            guard let highest = measured.map(\.pct).max() else {
                unbacked += 1
                report.failures.append("alert \(a.key) sent at \(a.at), but no reading had measured that window by then")
                continue
            }
            guard highest < threshold - 3 else { continue }
            unbacked += 1
            report.failures.append(String(format: "alert %@ sent at %@, but the window's readings never got above %.0f%%",
                                          a.key, "\(a.at)", highest))
        }
        // ...and every alert the dropdown called for went out at least once.
        var missing = 0
        for o in owed {
            let went = alerts.contains { a in
                let parts = a.key.split(separator: "|")
                guard parts.count == 3, String(parts[0]) == o.kind, String(parts[2]) == o.detail,
                      let epoch = Double(parts[1]) else { return false }
                return Window.same(Date(timeIntervalSince1970: epoch), o.resets)
            }
            if !went {
                missing += 1
                report.failures.append("alert \(o.kind) \(o.detail) was called for in the window resetting \(o.resets), and never sent")
            }
        }

        // The "This week" shares can't add up to more than the weekly card says (this Mac's spend is
        // part of it, never more), nor can History draw windows on top of each other, or a window
        // that never reached the cap higher than its readings (it would hold the next one's spend).
        // A capped window's readings stop at 100% while spend goes on, so it is drawn "100%+".
        // Only a breach that lasts: a wrong cap holds for as long as it's wrong, while a cloud rise Anthropic's % never
        // counts (Oct 29: $77.65 on one session in 4 minutes, the 5-hour and weekly % unmoved) is gone at the next
        // recalibration. Runs of breaches no more than one 10-minute step apart; a run shorter than 5 minutes passes.
        var runs: [[(at: Date, shares: Double, week: Double, cap: Double)]] = []
        for b in shareBreaches {
            if let last = runs.last?.last, b.at.timeIntervalSince(last.at) <= 660 { runs[runs.count - 1].append(b) } else { runs.append([b]) }
        }
        let brief = runs.filter { ($0.last!.at.timeIntervalSince($0.first!.at)) < 300 }
        if !brief.isEmpty {
            report.lines.append("5. \"This week\" shares: \(brief.count) brief run\(brief.count == 1 ? "" : "s") over the weekly card, "
                                + "under 5 minutes each (\(brief.map { "\($0.first!.at)" }.joined(separator: ", "))), allowed.")
        }
        shareBreaches = runs.filter { ($0.last!.at.timeIntervalSince($0.first!.at)) >= 300 }.flatMap { $0 }
        if let first = shareBreaches.first {
            // By day, so the cause shows: a few steps around a recalibration, or a whole span.
            var perDay: [String: Int] = [:]
            for b in shareBreaches { perDay[String("\(b.at)".prefix(10)), default: 0] += 1 }
            let days = perDay.sorted { $0.key < $1.key }.map { "\($0.key) ×\($0.value)" }.joined(separator: ", ")
            let worst = shareBreaches.max { $0.shares - $0.week < $1.shares - $1.week }!
            report.failures.append(String(format: "\"This week\" shares added up to more than the weekly card at %d steps "
                                          + "(%@); first %@ (%.0f%% of shares against %.0f%% weekly, weekly cap $%.0f), "
                                          + "worst %@ (%.0f%% against %.0f%%, cap $%.0f)",
                                          shareBreaches.count, days, "\(first.at)", first.shares, first.week, first.cap,
                                          "\(worst.at)", worst.shares, worst.week, worst.cap))
        }
        let h = history()
        for (a, b) in zip(h.windows, h.windows.dropFirst()) where b.start < a.end.addingTimeInterval(-60) {
            report.failures.append("History draws the windows \(a.start)–\(a.end) and \(b.start)–\(b.end) on top of each other")
        }
        // Each window's readings were taken while it was open, so some drawn window spans them all.
        var groups: [(first: Date, last: Date, reset: Date)] = []
        for r in readings {
            guard let w = r.fiveHour else { continue }
            if let i = groups.lastIndex(where: { Window.same($0.reset, w.resetsAt) }) {
                groups[i].last = r.at
            } else {
                groups.append((r.at, r.at, w.resetsAt))
            }
        }
        let drawnSince = clock().addingTimeInterval(-7 * 86400)
        for g in groups where g.reset > drawnSince.addingTimeInterval(3600) {
            let spanned = h.windows.contains { $0.start <= g.first.addingTimeInterval(60) && $0.end >= g.last.addingTimeInterval(-60) }
            if !spanned {
                report.failures.append("History has no window spanning the readings of the one resetting \(g.reset) "
                                       + "(\(g.first) to \(g.last))")
            }
        }
        // A drawn window holds only readings of its own 5 hours: one that has another window's
        // readings inside it (an early reset it wasn't cut at) is drawn too long.
        // One exact-backed window for each group of readings, no more: the early reset's window is its
        // own, not pinned to the one it cut short (which would draw a third, and count a cap twice).
        // Both counted from the same cutoff: History draws a window from the history log even where its readings fall
        // before the replay's first one (the logs start mid-window), so from the later of the two (Oct 29: a window
        // reset at Oct 23 02:50, drawn from the logs' first turn, had no readings in the replay).
        let cutoff = max(drawnSince, start).addingTimeInterval(6 * 3600)
        let groupsDrawn = groups.filter { $0.reset > cutoff }.count
        let exactDrawn = h.windows.filter { $0.exact && $0.end > cutoff }.count
        if exactDrawn != groupsDrawn {
            report.failures.append("History draws \(exactDrawn) windows backed by readings; the readings are of \(groupsDrawn)")
        }
        var strangers = 0
        for x in h.windows {
            for r in readings {
                guard let w = r.fiveHour, r.at > x.start.addingTimeInterval(60), r.at < x.end.addingTimeInterval(-60) else { continue }
                if x.start < w.resetsAt.addingTimeInterval(-5 * 3600 - 900) || x.end > w.resetsAt.addingTimeInterval(900) {
                    strangers += 1
                    if strangers == 1 {
                        report.failures.append("History draws \(x.start)–\(x.end) around a reading at \(r.at) of the window resetting "
                                               + "\(w.resetsAt), which doesn't fit inside it")
                    }
                    break
                }
            }
        }
        if strangers > 1 { report.failures.append("...and \(strangers - 1) more windows like it") }
        for w in h.windows where w.exact {
            // Its own readings: the ones whose reset falls where this window's 5 hours end.
            let seen = readings.compactMap(\.fiveHour)
                .filter { $0.resetsAt > w.start.addingTimeInterval(4.75 * 3600) && $0.resetsAt <= w.start.addingTimeInterval(5.25 * 3600) }
                .map(\.pct)
            if let top = seen.max(), top < 99, w.peak > top + 10 {
                report.failures.append(String(format: "History peaks the window from %@ at %.0f%% but its readings reached %.0f%%",
                                              "\(w.start)", w.peak, top))
            }
        }

        let span = String(format: "%.1f", end.timeIntervalSince(start) / 86400)
        report.lines.append("Replayed \(readings.count) exact readings over \(span) days, \(all.count) logged turns, \(times.count) steps.")
        report.lines.append("1. Window openings: \(openingChecks) checked (\(openingSlotBefore) opened the slot before, "
                            + "message logged just past a mark), \(openingSkipped) skipped before calibration, "
                            + "\(openingsMoved) moved by an early reset, \(openingsForeign) opened away from this Mac.")
        report.lines.append("2. Probe gate: \(gateChecks) points checked.")
        report.lines.append("3. Alerts: \(alerts.count) sent, \(duplicates) duplicate, \(unbacked) unbacked by a reading, \(missing) missing of \(owed.count) called for"
                            + (restarts.isEmpty ? "." : ", across \(restarts.count) early reset\(restarts.count == 1 ? "" : "s") (\(restarts.map(\.window).joined(separator: ", "))) that re-arm them."))
        // The floors in full from three days of readings on; a newer install, with less to replay, is held
        // to its share of them rather than failing for history it doesn't have yet.
        let history = min(1, end.timeIntervalSince(start) / (3 * 86400))
        // At least one of each, however short: a run that checked nothing proves nothing.
        func floor(_ full: Int) -> Int { max(1, Int(Double(full) * history)) }
        // The 5-hour floors by how long the readings carried a 5-hour window: none once the plan has no 5-hour
        // limit (a verified Ultra account) and the logs hold no 5-hour readings any more.
        // And none at all once the replay reaches the switch (a reading stamped `noFiveHourLimit`): from then no window
        // opens, so the days before it hold fewer openings and gate points than a full span would (Nov 4: 3 openings
        // and 8 gate points over 3.5 days of 5-hour readings failed floors of 4 and 10 on a meter that was fine).
        // What was checked must still pass.
        let fiveHourAt = readings.filter { $0.fiveHour != nil }.map(\.at)
        let fiveHourSpan = fiveHourAt.count >= 2 ? fiveHourAt.last!.timeIntervalSince(fiveHourAt[0]) : 0
        let switchedAt = readings.first { $0.noFiveHourLimit == true }?.at
        func floor5h(_ full: Int) -> Int {
            switchedAt == nil && fiveHourSpan > 0 ? max(1, Int(Double(full) * min(1, fiveHourSpan / (3 * 86400)))) : 0
        }
        if let switchedAt {
            report.lines.append("   5-hour floors waived: the plan's 5-hour limit ended \(Fmt.when(switchedAt)).")
        }
        if openingChecks < floor5h(Replay.minimum.openings) || openingSkipped > openingChecks {
            report.failures.append("only \(openingChecks) window openings checked (\(openingSkipped) skipped), "
                                   + "need \(floor5h(Replay.minimum.openings))")
        }
        if gateChecks < floor5h(Replay.minimum.gate) {
            report.failures.append("only \(gateChecks) probe gate points checked, need \(floor5h(Replay.minimum.gate))")
        }
        let checks = store.state.checks ?? []
        if accuracyUnscored > 0 {
            report.lines.append("   \(accuracyUnscored) estimates had the wrong window and went unscored.")
            // A few are an early reset caught between readings; many are estimates drawing the wrong
            // window, which scoring only the rest would hide.
            let attempts = accuracyUnscored + checks.count
            if accuracyUnscored >= 3, Double(accuracyUnscored) > 0.1 * Double(attempts) {
                report.failures.append("\(accuracyUnscored) of \(attempts) estimates had the wrong window (over 10%)")
            }
        }
        // The logs reach back 8 days, so only a week that began inside them can teach the weekly cap:
        // just after a rollover there is little or nothing to check, and demanding the full count then
        // would fail a meter that is fine. The weekly floor follows how long the readings it could learn
        // from span: the full count from half a week on, none below a day's worth (too few to judge by).
        let weeklyReplayable = readings.filter { r in
            guard let w = r.weekly else { return false }
            return w.pct >= 5 && w.restartedLate != true && w.resetsAt.addingTimeInterval(-7 * 86400) >= coveredFrom
        }
        let weeklySpan = (weeklyReplayable.last?.at).map { $0.timeIntervalSince(weeklyReplayable[0].at) } ?? 0
        // A check also needs a measured reading 15 to 60 minutes before it, and they come 15 minutes apart at
        // most: readings days apart (Nov 24 to Dec 9, 2026: Claude Code signed out, eight drop-ins from another
        // tool in 16 days) span a week and can be checked three times, so 1.3 failed "only 3 weekly accuracy
        // checks, need 21" on a meter that was fine. No more is asked than half of what could be checked.
        var checkable = 0
        var lastCheckable: Date?
        for r in weeklyReplayable {
            if let last = lastCheckable, r.at.timeIntervalSince(last) < 900 { continue }
            guard readings.contains(where: { (900...3600).contains(r.at.timeIntervalSince($0.at)) && Meter.measured(by: $0).contains("week") })
            else { continue }
            checkable += 1
            lastCheckable = r.at
        }
        let weeklyNeed = min(Replay.minimum.accuracy, Int(Double(Replay.minimum.accuracy) * weeklySpan / (3.5 * 86400)), checkable / 2)
        for (window, name, bar) in [("5h", "5-hour", Replay.accuracyBar.fiveHour), ("week", "weekly", Replay.accuracyBar.weekly)] {
            let errors = checks.filter { $0.window == window }.map { $0.estimated - $0.exact }
            let need = window == "week" ? (weeklyNeed < 8 ? 0 : weeklyNeed) : floor5h(Replay.minimum.accuracy)
            if need == 0, errors.count < 8 {
                report.lines.append("4. Accuracy, \(name): \(errors.count) checks, too few to judge ("
                                    + (window == "week" ? "the week began too recently for the logs to teach its cap, or its readings are too far apart to check)"
                                       : "no 5-hour readings to check against)"))
                continue
            }
            guard errors.count >= need else {
                report.lines.append("4. Accuracy, \(name): \(errors.count) checks")
                report.failures.append("only \(errors.count) \(name) accuracy checks, need \(need)")
                continue
            }
            let typical = errors.map(abs).reduce(0, +) / Double(errors.count)
            let bias = errors.reduce(0, +) / Double(errors.count)
            let worst = errors.max { abs($0) < abs($1) } ?? 0
            // How much the estimate grew over what the reading says it grew, summed over every check:
            // 1.00 is a right cap. A wrong one shows here even where the points are too few to move the
            // typical error (the weekly climbs about a point an hour).
            var mine = checks.filter { $0.window == window }
            // Use neither this Mac's logs nor the sessions list can see (Cowork, chat, another computer) moves
            // the reading and no estimate: Dec 14, 2026, 8:30 to 9:00 PM, the week rose 7 points over two
            // checks beside $2 of spend the meter could see (the week ran $10 to $23 a point), and 1.3 and 1.4
            // both failed "grew 0.60×" on a cap that was right. A check that came up 2 points or more short
            // with under a third of the rise estimated is set aside and said. Not when a third of the checks
            // that moved look that way: that is no burst, it is the cap.
            let moved = mine.filter { $0.exact - ($0.anchor ?? $0.exact) >= 1 }
            let unseen = mine.filter { c in
                let rose = c.exact - (c.anchor ?? c.exact)
                return c.exact - c.estimated >= 2 && c.estimated - (c.anchor ?? c.exact) < rose / 3
            }
            if !unseen.isEmpty, unseen.count * 3 <= moved.count {
                let points = unseen.reduce(0) { $0 + ($1.exact - ($1.anchor ?? $1.exact)) }
                report.lines.append(String(format: "   %d %@ check%@ set aside from the growth: %.0f points the logs and the sessions list show no spend for (%@).",
                                           unseen.count, name, unseen.count == 1 ? "" : "s", points,
                                           unseen.map { Fmt.when($0.at) }.joined(separator: ", ")))
                mine.removeAll { c in unseen.contains { $0.at == c.at } }
            }
            let measuredGrowth = mine.reduce(0) { $0 + ($1.exact - ($1.anchor ?? $1.exact)) }
            let estimatedGrowth = mine.reduce(0) { $0 + ($1.estimated - ($1.anchor ?? $1.exact)) }
            let growth = measuredGrowth > 0 ? estimatedGrowth / measuredGrowth : 1
            report.lines.append(String(format: "4. Accuracy, %@: ±%.2f typical over %d checks (bias %+.2f, worst %+.1f), bar ±%.1f; growth %.2f× what was measured",
                                       name, typical, errors.count, bias, worst, bar, growth))
            // (Only with enough measured growth to judge by: a few points are mostly rounding.)
            if measuredGrowth >= 5, abs(growth - 1) > Replay.growthBar {
                report.failures.append(String(format: "%@ estimates grew %.2f× what the readings measured, outside 1 ± %.2f (a wrong cap)",
                                              name, growth, Replay.growthBar))
            }
            if typical > bar {
                report.failures.append(String(format: "%@ estimates typically off by ±%.2f, over the ±%.1f bar", name, typical, bar))
            }
        }
        syntheticChecks(&report)
        return report
    }

    /// 6. Made-up cases the history log may never hold, run on this meter once the replay is done:
    /// the pace and chart after an early reset count only the spend since it, a window that lapsed
    /// since its last reading is stale and raises no threshold alert, the probe gate keeps clear of a
    /// walked window's reset, and a reading's open window is probed with nothing logged here.
    /// Set at a moment long before any real history, so nothing in the history log falls near it.
    private func syntheticChecks(_ report: inout ReplayReport) {
        let heldTurns = turns, heldState = store.state, heldClock = clock, heldCovered = coveredFrom
        let heldCloud = cloudSpend, heldCloudKnown = cloudKnown, heldCloudRead = cloudReadAt
        defer {
            turns = heldTurns
            store.state = heldState
            clock = heldClock
            coveredFrom = heldCovered
            cloudSpend = heldCloud
            cloudKnown = heldCloudKnown
            cloudReadAt = heldCloudRead
        }
        cloudReadAt = nil
        coveredFrom = .distantPast
        let mark = Date(timeIntervalSince1970: 999_999_600) // on a 10-minute mark
        // $15 a turn at 1M output tokens (Sonnet 4.5), $0.15 at 10k.
        func turn(_ at: Date, output: Int) -> Turn {
            Turn(key: "synthetic-\(Int(at.timeIntervalSince1970))", at: at, project: "synthetic", model: "claude-sonnet-4-5",
                 session: "synthetic", input: 0, output: output, cacheRead: 0, write5m: 0, write1h: 0, fast: false)
        }
        func setUp(now: Date, turns made: [Turn], reading: ExactReading?, cap5h: Double?, capWeek: Double?) {
            clock = { now }
            turns = made.sorted { $0.at < $1.at }
            var state = PersistedState()
            state.lastExact = reading
            state.calibration.cap5h = cap5h
            state.calibration.capWeek = capWeek
            store.state = state
        }
        var ran = 0
        func expect(_ ok: Bool, _ failure: String) {
            ran += 1
            if !ok { report.failures.append("synthetic: " + failure) }
        }

        // An early 5-hour reset 30 minutes ago, after $30 of spend (the whole cap) that no longer counts.
        var now = mark.addingTimeInterval(3 * 3600)
        var restart = now.addingTimeInterval(-1800)
        setUp(now: now,
              turns: [turn(now.addingTimeInterval(-2400), output: 1_000_000), turn(now.addingTimeInterval(-2100), output: 1_000_000),
                      turn(now.addingTimeInterval(-600), output: 10_000)],
              reading: ExactReading(at: now.addingTimeInterval(-60), source: "probe",
                                    fiveHour: Window(pct: 2, resetsAt: now.addingTimeInterval(2 * 3600),
                                                     at: now.addingTimeInterval(-60), restartedAt: restart)),
              cap5h: 30, capWeek: nil)
        recompute()
        if let f = snapshot.fiveHour {
            expect(f.capAt == nil && (f.atReset ?? 0) < 100,
                   "5-hour pace after an early reset counts the spend before it (lands at \(f.atReset ?? -1)%)")
            let charted = f.series.filter { $0.at < restart }.map(\.pct).max() ?? 0
            expect(charted == 0, "5-hour chart after an early reset climbs to \(charted)% before it")
        } else {
            expect(false, "no 5-hour card for a window open after an early reset")
        }

        // An early weekly reset 3 hours ago, after $30 of spend (the whole cap) that no longer counts.
        restart = now.addingTimeInterval(-3 * 3600)
        setUp(now: now,
              turns: [turn(now.addingTimeInterval(-5 * 3600), output: 1_000_000), turn(now.addingTimeInterval(-4 * 3600), output: 1_000_000),
                      turn(now.addingTimeInterval(-3600), output: 10_000)],
              reading: ExactReading(at: now.addingTimeInterval(-60), source: "probe",
                                    weekly: Window(pct: 1, resetsAt: now.addingTimeInterval(3 * 86400),
                                                   at: now.addingTimeInterval(-60), restartedAt: restart)),
              cap5h: nil, capWeek: 30)
        recompute()
        if let w = snapshot.weekly {
            expect(w.capAt == nil && (w.atReset ?? 0) < 100,
                   "weekly pace after an early reset counts the spend before it (lands at \(w.atReset ?? -1)%)")
        } else {
            expect(false, "no weekly card for a week open after an early reset")
        }

        // Both windows lapsed an hour ago (the Mac slept across the resets); $15 logged since, past both caps.
        setUp(now: now,
              turns: [turn(now.addingTimeInterval(-1200), output: 1_000_000)],
              reading: ExactReading(at: now.addingTimeInterval(-4200), source: "probe",
                                    fiveHour: Window(pct: 50, resetsAt: now.addingTimeInterval(-3600), at: now.addingTimeInterval(-4200)),
                                    weekly: Window(pct: 50, resetsAt: now.addingTimeInterval(-3600), at: now.addingTimeInterval(-4200))),
              cap5h: 10, capWeek: 10)
        recompute()
        let lapsed = [snapshot.fiveHour, snapshot.weekly].compactMap { $0 }
        expect(lapsed.count == 2 && lapsed.allSatisfy { $0.stale && !$0.idle },
               "a window lapsed since its last reading isn't marked stale")
        var keys: [String] = []
        let notifier = Notifier(store: store) { keys.append($0) }
        notifier.check(snapshot, now: now, post: true)
        let thresholds = keys.filter { $0.hasPrefix(Meter.fiveHourTitle + "|") || $0.hasPrefix(Meter.weeklyTitle + "|") }
        expect(thresholds.isEmpty, "a lapsed window nothing has measured raised \(thresholds.joined(separator: ", "))")

        // The probe gate near the end of a window walked from a message (none of it measured).
        setUp(now: mark,
              turns: [turn(mark.addingTimeInterval(30), output: 10_000)],
              reading: ExactReading(at: mark.addingTimeInterval(-7200), source: "probe",
                                    fiveHour: Window(pct: 10, resetsAt: mark.addingTimeInterval(-3600), at: mark.addingTimeInterval(-7200))),
              cap5h: 10, capWeek: nil)
        expect(windowOpen(mark.addingTimeInterval(4 * 3600)), "probe blocked inside a window walked from a message")
        expect(!windowOpen(mark.addingTimeInterval(5 * 3600 - 60)),
               "probe would run a minute before a walked window's reset, and could open the next one")

        // Use only away from this Mac: the reading's window is open, nothing is logged here.
        now = mark
        setUp(now: now, turns: [],
              reading: ExactReading(at: now.addingTimeInterval(-120), source: "probe",
                                    fiveHour: Window(pct: 10, resetsAt: now.addingTimeInterval(3600), at: now.addingTimeInterval(-120))),
              cap5h: nil, capWeek: nil)
        expect(windowOpen(now), "no probe while the last reading's window is open, with nothing logged on this Mac")

        // A window opened away from this Mac after the last reading's ended: the usage report lists it.
        setUp(now: now, turns: [],
              reading: ExactReading(at: now.addingTimeInterval(-7200), source: "probe",
                                    fiveHour: Window(pct: 66, resetsAt: now.addingTimeInterval(-1800), at: now.addingTimeInterval(-7200))),
              cap5h: nil, capWeek: nil)
        expect(!windowOpen(now), "probe allowed with no window open anywhere")
        store.state.sessionResets = now.addingTimeInterval(4 * 3600)
        expect(windowOpen(now), "no probe in a window the usage report lists, opened away from this Mac")
        expect(!windowOpen(now.addingTimeInterval(4 * 3600 - 60)),
               "probe would run a minute before the report's window resets, and could open the next one")
        // A report listing the reading's own window adds nothing once that window has ended.
        store.state.sessionResets = now.addingTimeInterval(-1800)
        expect(!windowOpen(now), "an ended window from the usage report let a probe through")

        // No 5-hour limit (a verified Ultra account, Oct 30, 2026): two usage reports without a session limit switch
        // it, one read twice doesn't; then no 5-hour card (none drawn from the logs either, after the held window's
        // reset), the week in the menu bar, a probe's 5-hour window ignored, and a report listing one switches back.
        now = mark
        let weekResets = now.addingTimeInterval(3 * 86400)
        setUp(now: now, turns: [turn(now.addingTimeInterval(-300), output: 10_000)],
              reading: ExactReading(at: now.addingTimeInterval(-120), source: "probe",
                                    fiveHour: Window(pct: 30, resetsAt: now.addingTimeInterval(3600), at: now.addingTimeInterval(-120)),
                                    weekly: Window(pct: 40, resetsAt: weekResets, at: now.addingTimeInterval(-120))),
              cap5h: 10, capWeek: 100)
        noteSessionLimit(false, at: now.addingTimeInterval(-900))
        noteSessionLimit(false, at: now.addingTimeInterval(-900))
        expect(!noFiveHourLimit, "one usage report without a session limit (read twice) took the 5-hour limit away")
        noteSessionLimit(nil, at: now.addingTimeInterval(-600))
        expect(!noFiveHourLimit, "a usage report with no limits to go by counted toward taking the 5-hour limit away")
        noteSessionLimit(false, at: now)
        recompute()
        expect(noFiveHourLimit && snapshot.noFiveHourLimit && snapshot.fiveHour == nil,
               "two usage reports without a session limit left the 5-hour card up")
        expect(snapshot.menuPct == snapshot.weekly?.pct && !snapshot.menuTitle.contains(" wk ")
               && snapshot.menuTitle.hasPrefix((snapshot.weekly?.exact == true ? "" : "~") + Fmt.pct(snapshot.weekly?.pct ?? -1)),
               "with no 5-hour limit the menu bar isn't the week's (\(snapshot.menuTitle), ring \(snapshot.menuPct)%)")
        absorb(ExactReading(at: now.addingTimeInterval(30), source: "probe",
                            fiveHour: Window(pct: 31, resetsAt: now.addingTimeInterval(3600)),
                            weekly: Window(pct: 41, resetsAt: weekResets)))
        expect(store.state.lastExact?.fiveHour == nil && store.state.lastExact?.weekly?.pct == 41,
               "with no 5-hour limit a probe's 5-hour window was kept, or its week dropped")
        let later = now.addingTimeInterval(3 * 3600)
        turns.append(turn(later.addingTimeInterval(-120), output: 10_000))
        clock = { later }
        recompute()
        expect(snapshot.fiveHour == nil && !history().windows.contains { $0.start >= now },
               "with no 5-hour limit a 5-hour window was drawn from the logs")
        expect(windowOpen(later), "with no 5-hour limit, no probe right after a message")
        expect(!windowOpen(later.addingTimeInterval(1200)), "with no 5-hour limit, probes ran with nothing to measure")
        // The usage report floors its reset to the minute: a week a minute off at the same % is the same week.
        store.state.reportWeek = Window(pct: store.state.lastExact?.weekly?.pct ?? 0, resetsAt: weekResets.addingTimeInterval(-60))
        expect(!windowOpen(later.addingTimeInterval(1200)), "with no 5-hour limit, a usage report's week a minute off let probes run")
        noteSessionLimit(true, at: later)
        recompute()
        expect(!noFiveHourLimit && snapshot.fiveHour != nil, "a usage report listing a session limit didn't bring the 5-hour card back")

        // A week four hours old, 5% used after one busy sitting: no cap time, no "cap" title, no pace line
        // (1.0: it read "out Tue 5:30 AM" in orange, and History projected 179%).
        now = mark
        let youngResets = now.addingTimeInterval(7 * 86400 - 4 * 3600)
        setUp(now: now, turns: (1...8).map { turn(now.addingTimeInterval(-Double($0) * 900), output: 30_000) },
              reading: ExactReading(at: now.addingTimeInterval(-60), source: "probe",
                                    weekly: Window(pct: 5, resetsAt: youngResets, at: now.addingTimeInterval(-60))),
              cap5h: nil, capWeek: 100)
        noteSessionLimit(false, at: now.addingTimeInterval(-900))
        noteSessionLimit(false, at: now)
        recompute()
        expect(noFiveHourLimit && snapshot.weekly?.capAt == nil && snapshot.capWarning == nil
               && !snapshot.menuTitle.contains("cap") && snapshot.weekly?.projection == "Measuring pace…",
               "a week four hours old projected a cap from one sitting (\(snapshot.menuTitle), \(snapshot.weekly?.projection ?? "no line"))")
        // Its reset passed with no weekly cap learned: the card stays up, estimated, not gone with the week.
        setUp(now: now, turns: [],
              reading: ExactReading(at: now.addingTimeInterval(-86400), source: "probe",
                                    weekly: Window(pct: 60, resetsAt: now.addingTimeInterval(-3600), at: now.addingTimeInterval(-86400))),
              cap5h: nil, capWeek: nil)
        noteSessionLimit(false, at: now.addingTimeInterval(-900))
        noteSessionLimit(false, at: now)
        recompute()
        expect(snapshot.weekly != nil && snapshot.weekly?.exact == false, "the weekly card vanished after a reset with no cap learned")
        // The title's run-out time says AM or PM, and gives up the word "cap" before it would overflow the notch gap.
        let longCap = Fmt.fittingTitle(["~99% · cap Wed 10:49 AM", "~99% · Wed 10:49 AM"])
        let shortCap = Fmt.fittingTitle(["31% · cap 10:49 AM", "31% · 10:49 AM"])
        expect(longCap == "~99% · Wed 10:49 AM" && shortCap == "31% · cap 10:49 AM"
               && Fmt.titleWidth("~99% · Wed 10:49 AM") <= Fmt.titleTextBudget,
               "the title's run-out time didn't fit beside the notch (\(longCap), \(shortCap))")

        // The weekly cap warning with no 5-hour limit (Nov 10): a week four days old at 90%, the last day's pace
        // 30 points an hour ($15 every half hour against a $100 cap), so the cap is 20 minutes out. One alert, not
        // repeated on the next tick; none when the cap is two hours out, nor from a week nothing has measured lately.
        func weekPaceKeys(pct: Double, measured: TimeInterval) -> (first: [String], again: [String]) {
            setUp(now: now, turns: (1...48).map { turn(now.addingTimeInterval(300 - Double($0) * 1800), output: 1_000_000) },
                  reading: ExactReading(at: now.addingTimeInterval(-60), source: "probe",
                                        weekly: Window(pct: pct, resetsAt: now.addingTimeInterval(3 * 86400),
                                                       at: now.addingTimeInterval(-measured))),
                  cap5h: nil, capWeek: 100)
            noteSessionLimit(false, at: now.addingTimeInterval(-900))
            noteSessionLimit(false, at: now)
            recompute()
            var sent: [String] = []
            let notifier = Notifier(store: store) { sent.append($0) }
            notifier.check(snapshot, now: now, post: true)
            let first = sent.filter { $0.hasPrefix(Notifier.weekPace + "|") }
            notifier.check(snapshot, now: now, post: true)
            return (first, sent.filter { $0.hasPrefix(Notifier.weekPace + "|") })
        }
        let onPace = weekPaceKeys(pct: 90, measured: 60)
        let capLead = snapshot.weekly?.capAt.map { $0.timeIntervalSince(now) } ?? -1
        expect(noFiveHourLimit && abs(capLead - 1200) < 5 && snapshot.capWarning != nil,
               "a week at 90% climbing 30 points an hour isn't 20 minutes from its cap (\(Int(capLead)) s)")
        expect(onPace.first.count == 1, "the weekly cap 20 minutes out with no 5-hour limit sent \(onPace.first.count) cap warnings, not one")
        expect(onPace.again.count == 1, "the weekly cap warning went out again on the next tick")
        let farOff = weekPaceKeys(pct: 40, measured: 60)
        expect(snapshot.weekly?.capAt != nil && farOff.again.isEmpty, "a weekly cap two hours out raised its 30-minute warning")
        let unmeasured = weekPaceKeys(pct: 90, measured: 1200)
        expect(snapshot.weekly?.stale == true && snapshot.weekly?.capAt != nil && unmeasured.again.isEmpty,
               "a week nothing has measured for 20 minutes raised a cap warning")

        // The Fable limit's 80% and 95% (Nov 10): a reading at 96% sends both once (one banner: the lower is recorded
        // without its own); nothing once its week has lapsed, and nothing while the plan has no Fable limit.
        func fableKeys(_ reading: Window?, none: Date? = nil, at when: Date) -> [String] {
            setUp(now: when, turns: [], reading: nil, cap5h: nil, capWeek: nil)
            store.state.fable = reading
            store.state.fableNone = none
            recompute()
            var sent: [String] = []
            let notifier = Notifier(store: store) { sent.append($0) }
            notifier.check(snapshot, now: when, post: true)
            notifier.check(snapshot, now: when, post: true)
            return sent.filter { $0.hasPrefix(Notifier.fable + "|") }.map { String($0.split(separator: "|")[2]) }.sorted()
        }
        let fableWeek = Window(pct: 96, resetsAt: now.addingTimeInterval(2 * 86400), at: now.addingTimeInterval(-60))
        let fableSent = fableKeys(fableWeek, at: now)
        expect(snapshot.fable?.limit?.pct == 96 && fableSent == ["80", "95"],
               "a Fable reading at 96% sent \(fableSent.isEmpty ? "nothing" : fableSent.joined(separator: ", ")), not 80 and 95 once each")
        let fableLapsed = fableKeys(fableWeek, at: fableWeek.resetsAt.addingTimeInterval(60))
        expect(snapshot.fable?.limit == nil && fableLapsed.isEmpty, "a Fable reading whose week has reset still alerted")
        let fableNone = fableKeys(nil, none: now.addingTimeInterval(-60), at: now)
        expect(fableNone.isEmpty, "a plan with no Fable limit raised a Fable alert")

        // The cap warning shared in state.json for other tools (Nov 11): after every recompute the state holds what
        // the menu bar has (`snapshot.capWarning`, the held warning), filed under the window that leads it.
        // With a 5-hour limit: a window at 50% with two hours left, a $100 cap, and a week that isn't the one meant.
        now = mark.addingTimeInterval(3 * 3600)
        let fiveResets = now.addingTimeInterval(2 * 3600), sharedWeek = now.addingTimeInterval(3 * 86400)
        func fiveShared(_ made: [Turn]) -> CapWarning? {
            setUp(now: now, turns: made,
                  reading: ExactReading(at: now.addingTimeInterval(-60), source: "probe",
                                        fiveHour: Window(pct: 50, resetsAt: fiveResets, at: now.addingTimeInterval(-60)),
                                        weekly: Window(pct: 20, resetsAt: sharedWeek, at: now.addingTimeInterval(-60))),
                  cap5h: 100, capWeek: 1000)
            recompute()
            return store.state.capWarning
        }
        func said(_ c: CapWarning?) -> String {
            guard let c else { return "nothing shared" }
            return "\(c.window.rawValue), cap \(c.capAt.map { String(Int($0.timeIntervalSince(now))) + " s out" } ?? "none")"
        }
        let quietTurn = [turn(now.addingTimeInterval(-600), output: 10_000)]
        var shared = fiveShared(quietTurn)
        expect(!noFiveHourLimit && snapshot.capWarning == nil && shared?.window == .fiveHour && shared?.capAt == nil
               && shared?.resetsAt == fiveResets && shared?.at == now,
               "a calm 5-hour window isn't shared as the 5-hour window with no warning (\(said(shared)))")
        // $45 in the last 45 minutes: 60 points an hour, so the cap is 50 minutes out, well before the reset.
        shared = fiveShared([2400, 1500, 600].map { turn(now.addingTimeInterval(-$0), output: 1_000_000) })
        let fiveLead = shared?.capAt.map { $0.timeIntervalSince(now) } ?? -1
        expect(snapshot.capWarning != nil && shared?.capAt == snapshot.capWarning && abs(fiveLead - 3000) < 5
               && shared?.window == .fiveHour && shared?.resetsAt == fiveResets,
               "the 5-hour cap 50 minutes out isn't shared as the menu bar has it (\(said(shared)))")
        // The pace eases to land at 98%: the menu bar holds its warning at the reset, and so does the shared one.
        shared = fiveShared([turn(now.addingTimeInterval(-600), output: 1_200_000)])
        expect(snapshot.fiveHour?.capAt == nil && snapshot.capWarning == fiveResets && shared?.capAt == fiveResets,
               "a held 5-hour warning (pace landing at \(Int(snapshot.fiveHour?.atReset ?? -1))%) isn't shared as held (\(said(shared)))")
        shared = fiveShared(quietTurn)
        expect(snapshot.capWarning == nil && shared?.capAt == nil && shared?.window == .fiveHour,
               "the 5-hour warning stayed shared after the menu bar dropped it (\(said(shared)))")
        // With no 5-hour limit the week leads: the weekly cap warning's own case (90%, 30 points an hour), then a calm week.
        func weekShared(pct: Double, _ made: [Turn]) -> CapWarning? {
            setUp(now: now, turns: made,
                  reading: ExactReading(at: now.addingTimeInterval(-60), source: "probe",
                                        weekly: Window(pct: pct, resetsAt: sharedWeek, at: now.addingTimeInterval(-60))),
                  cap5h: 100, capWeek: 100)
            noteSessionLimit(false, at: now.addingTimeInterval(-900))
            noteSessionLimit(false, at: now)
            recompute()
            return store.state.capWarning
        }
        shared = weekShared(pct: 90, (1...48).map { turn(now.addingTimeInterval(300 - Double($0) * 1800), output: 1_000_000) })
        let weekLead = shared?.capAt.map { $0.timeIntervalSince(now) } ?? -1
        expect(noFiveHourLimit && snapshot.capWarning != nil && shared?.capAt == snapshot.capWarning && abs(weekLead - 1200) < 5
               && shared?.window == .week && shared?.resetsAt == sharedWeek && shared?.at == now,
               "the weekly cap 20 minutes out with no 5-hour limit isn't shared as the menu bar has it (\(said(shared)))")
        shared = weekShared(pct: 40, quietTurn)
        expect(noFiveHourLimit && snapshot.capWarning == nil && shared?.window == .week && shared?.capAt == nil
               && shared?.resetsAt == sharedWeek,
               "a calm week with no 5-hour limit isn't shared as the week with no warning (\(said(shared)))")
        // No reading at all: still shared, as "not warning", so a reader can tell this meter from one before 1.2.
        setUp(now: now, turns: [], reading: nil, cap5h: nil, capWeek: nil)
        recompute()
        shared = store.state.capWarning
        expect(shared != nil && shared?.capAt == nil && shared?.resetsAt == nil && shared?.window == .fiveHour,
               "with no reading the cap warning isn't shared as worked out and off (\(said(shared)))")

        // When the file is written for it: on, off, another window or reset, a cap time 5 minutes off, a copy 10 minutes
        // old or dated ahead of the clock. Not for a wobble, nor on every tick.
        let wrote = CapWarning(window: .week, capAt: now.addingTimeInterval(3600), resetsAt: sharedWeek, at: now)
        func next(_ after: TimeInterval, _ change: (inout CapWarning) -> Void = { _ in }) -> CapWarning {
            var c = wrote
            c.at = now.addingTimeInterval(after)
            change(&c)
            return c
        }
        expect(wrote.needsWrite(over: nil), "a cap warning never written isn't written")
        expect(!next(10).needsWrite(over: wrote) && !next(590) { $0.capAt = now.addingTimeInterval(3600 + 290) }.needsWrite(over: wrote),
               "the state file is rewritten for an unchanged cap warning, or one that moved under 5 minutes")
        expect(next(10) { $0.capAt = nil }.needsWrite(over: wrote)
               && wrote.needsWrite(over: next(-10) { $0.capAt = nil }),
               "the state file isn't rewritten when the cap warning turns on or off")
        expect(next(10) { $0.capAt = now.addingTimeInterval(3600 - 300) }.needsWrite(over: wrote)
               && next(10) { $0.capAt = now.addingTimeInterval(3600 + 300) }.needsWrite(over: wrote),
               "the state file isn't rewritten when the cap time moves 5 minutes")
        expect(next(10) { $0.window = .fiveHour }.needsWrite(over: wrote)
               && next(10) { $0.resetsAt = sharedWeek.addingTimeInterval(7 * 86400) }.needsWrite(over: wrote)
               && next(10) { $0.resetsAt = nil }.needsWrite(over: wrote),
               "the state file isn't rewritten when the cap warning moves to another window or reset")
        expect(next(600).needsWrite(over: wrote) && !next(599).needsWrite(over: wrote) && next(-120).needsWrite(over: wrote),
               "the shared cap warning's time isn't kept fresh (10 minutes, or a copy dated ahead of the clock)")

        // The file itself. A 1.1 state file (no capWarning) loads as before; the new field sits beside the fields the
        // usage band reads (`lastExact.at`, `.weekly`, `.fiveHour`, `.noFiveHourLimit`, `fable`) and changes none of
        // them: taking the capWarning block back out of the text leaves the 1.1 text, byte for byte.
        let epoch = Date(timeIntervalSince1970: 1_000_000_000), epochReset = epoch.addingTimeInterval(3 * 86400)
        let stamp = "2001-09-09T01:46:40.000Z", stampReset = "2001-09-12T01:46:40.000Z"
        func written(_ state: PersistedState) -> String {
            (try? JSONCoding.encoder(pretty: true).encode(state)).flatMap { String(data: $0, encoding: .utf8) } ?? ""
        }
        func read(_ text: String) -> PersistedState? { try? JSONCoding.decoder().decode(PersistedState.self, from: Data(text.utf8)) }
        func block(_ key: String, in text: String) -> String {
            var out: [Substring] = [], inside = false
            for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
                if line.hasPrefix("  \"\(key)\" : {") { inside = true }
                if inside { out.append(line) }
                if inside, line == "  }," || line == "  }" { break }
            }
            return out.joined(separator: "\n")
        }
        func dropping(_ key: String, from text: String) -> String {
            let cut = block(key, in: text)
            return cut.isEmpty ? text : text.replacingOccurrences(of: cut + "\n", with: "")
        }
        let fromOnePointOne = """
            {"calibration":{"capWeek":2000},"fable":{"at":"\(stamp)","pct":68,"resetsAt":"\(stampReset)"},\
            "fiveHourGoneSince":"\(stamp)","lastExact":{"at":"\(stamp)","extras":{},"noFiveHourLimit":true,"source":"probe",\
            "weekly":{"at":"\(stamp)","pct":79,"resetsAt":"\(stampReset)"}},"noSessionReads":2,"notified":["pace-week|1|x"]}
            """
        let old = read(fromOnePointOne)
        expect(old != nil && old?.damaged == false && old?.capWarning == nil && old?.lastExact?.at == epoch
               && old?.lastExact?.weekly?.pct == 79 && old?.lastExact?.weekly?.resetsAt == epochReset
               && old?.lastExact?.noFiveHourLimit == true && old?.lastExact?.fiveHour == nil && old?.fable?.pct == 68
               && old?.fiveHourGoneSince == epoch && old?.notified == ["pace-week|1|x"],
               "a 1.1 state file without capWarning doesn't load as it did")
        var fileState = old ?? PersistedState()
        let before = written(fileState)
        fileState.capWarning = CapWarning(window: .week, capAt: epoch.addingTimeInterval(1200), resetsAt: epochReset, at: epoch)
        let after = written(fileState)
        let sharedBlock = """
              "capWarning" : {
                "at" : "\(stamp)",
                "capAt" : "2001-09-09T02:06:40.000Z",
                "resetsAt" : "\(stampReset)",
                "window" : "week"
              },
            """
        expect(block("capWarning", in: after) == sharedBlock, "capWarning isn't written in the shape readers were told:\n" + block("capWarning", in: after))
        expect(!before.isEmpty && before != after && dropping("capWarning", from: after) == before,
               "writing capWarning changed other fields of the state file")
        let bandWeek = """
              "lastExact" : {
                "at" : "\(stamp)",
                "extras" : {

                },
                "noFiveHourLimit" : true,
                "source" : "probe",
                "weekly" : {
                  "at" : "\(stamp)",
                  "pct" : 79,
                  "resetsAt" : "\(stampReset)"
                }
              },
            """
        let bandFable = """
              "fable" : {
                "at" : "\(stamp)",
                "pct" : 68,
                "resetsAt" : "\(stampReset)"
              },
            """
        expect(block("lastExact", in: after) == bandWeek && block("fable", in: after) == bandFable,
               "the fields the usage band reads (lastExact, fable) changed in the state file:\n" + block("lastExact", in: after) + "\n" + block("fable", in: after))
        let back = read(after)
        expect(back?.capWarning == fileState.capWarning && back?.damaged == false && back.map(written) == after,
               "a state file with capWarning doesn't read back as written")
        // Not warning: the object stays, without capAt. A reader's null reads the same; a shape from another version is
        // dropped without setting the file aside.
        fileState.capWarning?.capAt = nil
        let calm = written(fileState)
        expect(block("capWarning", in: calm).contains("\"window\" : \"week\"") && !block("capWarning", in: calm).contains("capAt")
               && read(calm)?.capWarning == fileState.capWarning && dropping("capWarning", from: calm) == before,
               "a cap warning that is off isn't written as the object without capAt")
        let withNull = read(#"{"capWarning":{"at":"2001-09-09T01:46:40.000Z","capAt":null,"window":"fiveHour"}}"#)
        expect(withNull?.capWarning == CapWarning(window: .fiveHour, capAt: nil, resetsAt: nil, at: epoch) && withNull?.damaged == false,
               "capWarning with a null capAt and no reset doesn't load")
        let oddShape = read(#"{"capWarning":{"window":"month"},"lastExact":{"at":"2001-09-09T01:46:40.000Z","source":"probe"}}"#)
        expect(oddShape != nil && oddShape?.capWarning == nil && oddShape?.damaged == false && oddShape?.lastExact?.at == epoch,
               "a capWarning this version can't read spoiled the rest of the state file")
        // A plan with a 5-hour limit: `lastExact.fiveHour` beside the new field, unchanged too.
        var withFive = PersistedState()
        withFive.lastExact = ExactReading(at: epoch, source: "probe", fiveHour: Window(pct: 31.5, resetsAt: epoch.addingTimeInterval(7200), at: epoch),
                                          weekly: Window(pct: 79, resetsAt: epochReset, at: epoch))
        let fiveBefore = written(withFive)
        withFive.capWarning = CapWarning(window: .fiveHour, capAt: nil, resetsAt: epoch.addingTimeInterval(7200), at: epoch)
        let fiveAfter = written(withFive)
        expect(fiveAfter.contains("\"window\" : \"fiveHour\"") && dropping("capWarning", from: fiveAfter) == fiveBefore
               && block("lastExact", in: fiveAfter).contains("""
                    "fiveHour" : {
                      "at" : "\(stamp)",
                      "pct" : 31.5,
                      "resetsAt" : "2001-09-09T03:46:40.000Z"
                    },
                """),
               "lastExact.fiveHour changed beside capWarning in the state file")
        now = mark // the checks below count from the mark again
        clock = { now }

        // A row's model is the session's own loop, never a helper's (Nov 10). A Fable session whose newest turn is
        // a Haiku subagent's is still Fable in Burning now, with the helper's spend counted; one whose own loop
        // last ran two hours ago, helpers since, is found further back; with no turn of its own, the helper's stands.
        func made(_ ago: TimeInterval, _ model: String, cacheRead: Int = 0, write1h: Int = 0, sidechain: Bool = false) -> Turn {
            Turn(key: "synthetic-own-\(model)-\(Int(ago))", at: now.addingTimeInterval(-ago), project: "synthetic", model: model,
                 session: "synthetic", input: 0, output: 100_000, cacheRead: cacheRead, write5m: 0, write1h: write1h, fast: false,
                 sidechain: sidechain)
        }
        let fableName = Fmt.model("claude-fable-5-2"), haikuName = Fmt.model("claude-haiku-4-5")
        var own = made(600, "claude-fable-5-2")
        var helper = made(120, "claude-haiku-4-5", sidechain: true)
        setUp(now: now, turns: [own, helper], reading: nil, cap5h: nil, capWeek: nil)
        recompute()
        var row = snapshot.burning.first { $0.id == "synthetic" }
        expect(row?.model == fableName, "a Fable session whose newest turn is a Haiku helper's burns as \(row?.model ?? "nothing"), not \(fableName)")
        expect(row.map { abs($0.perHour - (own.cost + helper.cost) / (Self.burnLookback / 3600)) < 0.01 } ?? false,
               "Burning now's $/hr left out the helper's spend ($\(row?.perHour ?? -1)/hr)")
        setUp(now: now, turns: [made(7200, "claude-fable-5-2"), helper], reading: nil, cap5h: nil, capWeek: nil)
        recompute()
        row = snapshot.burning.first { $0.id == "synthetic" }
        expect(row?.model == fableName, "a session whose own loop last ran two hours ago took its helper's model (\(row?.model ?? "nothing"))")
        setUp(now: now, turns: [helper], reading: nil, cap5h: nil, capWeek: nil)
        recompute()
        row = snapshot.burning.first { $0.id == "synthetic" }
        expect(row?.model == haikuName, "a session with no turn of its own isn't shown by its helper's model (\(row?.model ?? "nothing"))")
        // Going cold the same way: quiet since the helper's turn 16 minutes ago, it is the Fable loop's 400k-token
        // context that would be written again, an hour after that loop's own last turn.
        own = made(1200, "claude-fable-5-2", cacheRead: 400_000, write1h: 1_000)
        helper = made(960, "claude-haiku-4-5", sidechain: true)
        setUp(now: now, turns: [own, helper], reading: nil, cap5h: nil, capWeek: nil)
        recompute()
        let cold = snapshot.cooling.first { $0.id == "synthetic" }
        expect(cold?.model == fableName && cold?.coldAt == own.at.addingTimeInterval(3600) && (cold?.extra ?? 0) > 5
               && !snapshot.burning.contains { $0.id == "synthetic" },
               "Going cold shows a Fable session by its helper (\(cold?.model ?? "no row"), +$\(cold?.extra ?? -1))")

        // The API credits pace divides by the days the cost report reaches back, 1 to 7 (Nov 10): three days of
        // $3 are $3 a day, not $9 over 7; ten days of $7 are still the last seven's $7 a day.
        func pace(days: Int, each: Double) -> Double? {
            let buckets = (1...days).map { ConsoleCredits.Bucket(start: now.addingTimeInterval(-Double($0) * 86400), amount: each) }
            return ConsoleCredits.tally(buckets, anchor: CreditAnchor(left: 100, setAt: now.addingTimeInterval(-12 * 86400)), now: now).perDay
        }
        expect(pace(days: 3, each: 3).map { abs($0 - 3) < 0.001 } ?? false, "three days of API spend weren't divided by three (\(pace(days: 3, each: 3) ?? -1) a day)")
        expect(pace(days: 10, each: 7).map { abs($0 - 7) < 0.001 } ?? false, "ten days of API spend weren't the last seven's average (\(pace(days: 10, each: 7) ?? -1) a day)")

        // The usage report's reset text, read on its own: each way it may print one, against the moment it
        // means. `now` is 9:40 PM on Saturday Sep 8 in New York. Only the date form had been seen ("Oct 14 at
        // 2:59pm"); the 5-hour line can print a time alone, which before v0.9.25 read as nothing.
        let newYork = TimeZone(identifier: "America/New_York")!
        var nyCal = Calendar(identifier: .gregorian)
        nyCal.timeZone = newYork
        func inNewYork(_ day: Int, _ hour: Int, _ minute: Int) -> Date? {
            nyCal.date(from: DateComponents(year: 2001, month: 9, day: day, hour: hour, minute: minute))
        }
        let in4h45 = now.addingTimeInterval(17_100), in45 = now.addingTimeInterval(2_700)
        let forms: [(String, Date?)] = [
            ("Sep 12 at 3pm (America/New_York)", inNewYork(12, 15, 0)),
            ("Sep 12 at 2:59pm (America/New_York)", inNewYork(12, 14, 59)),
            ("Sep 12, 2001 at 3:00 PM (America/New_York)", inNewYork(12, 15, 0)),
            ("September 12th at 3pm (America/New_York)", inNewYork(12, 15, 0)),
            ("Sep 12, 3pm (America/New_York)", inNewYork(12, 15, 0)),
            ("12 Sep at 3pm (America/New_York)", inNewYork(12, 15, 0)),
            ("Wed at 3pm (America/New_York)", inNewYork(12, 15, 0)),
            ("10:50pm (America/New_York)", inNewYork(8, 22, 50)),
            ("10:50 PM (America/New_York)", inNewYork(8, 22, 50)),
            ("22:50 (America/New_York)", inNewYork(8, 22, 50)),
            ("12:50am (America/New_York)", inNewYork(9, 0, 50)),
            ("9:38pm (America/New_York)", inNewYork(8, 21, 38)), // floored, just past: today's, not tomorrow's
            ("9:30pm (America/New_York)", inNewYork(9, 21, 30)), // well past: tomorrow's
            ("today at 10:50pm (America/New_York)", inNewYork(8, 22, 50)),
            ("tomorrow at 9am (America/New_York)", inNewYork(9, 9, 0)),
            ("in 4 hr 45 min", in4h45), ("in 4h 45m", in4h45), ("in 45 min", in45),
            ("soon", nil), ("14", nil), ("13pm", nil), ("24:00", nil), ("Sep 12", nil), ("in a while", nil),
        ]
        for (text, want) in forms {
            let got = Probe.parseReset(text, now: now)
            let same = got.flatMap { g in want.map { abs(g.timeIntervalSince($0)) < 1 } } ?? (got == nil && want == nil)
            expect(same, "the reset \"\(text)\" read as \(got.map { "\($0)" } ?? "nothing"), not \(want.map { "\($0)" } ?? "nothing")")
        }

        // And through the whole report: a window opened away from this Mac after the last reading's ended,
        // its 5-hour line printing the reset (3 h 10 min away, 12:50 AM New York) in each plausible form.
        let due = now.addingTimeInterval(11_400)
        func printed(_ format: String) -> String {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.timeZone = newYork
            f.dateFormat = format
            return f.string(from: due)
        }
        let ended = ExactReading(at: now.addingTimeInterval(-7200), source: "probe",
                                 fiveHour: Window(pct: 66, resetsAt: now.addingTimeInterval(-1800), at: now.addingTimeInterval(-7200)))
        let sessionForms = [printed("h:mma").lowercased() + " (America/New_York)", printed("h:mm a") + " (America/New_York)",
                            printed("HH:mm") + " (America/New_York)", printed("MMM d 'at' h:mma").lowercased() + " (America/New_York)",
                            "tomorrow at " + printed("h:mma").lowercased() + " (America/New_York)", "in 3 hr 10 min"]
        for form in sessionForms {
            setUp(now: now, turns: [], reading: ended, cap5h: nil, capWeek: nil)
            let report = "Current session: 12% used · resets \(form)\n"
                + "Current week (all models): 40% used · resets Sep 12 at 3pm (America/New_York)"
            takeFable(Probe.parseUsageText(report, now: now), at: now)
            let got = store.state.sessionResets
            expect(got.map { abs($0.timeIntervalSince(due)) < 60 } ?? false,
                   "the usage report's 5-hour reset \"\(form)\" went into sessionResets as \(got.map { "\($0)" } ?? "nothing")")
            expect(windowOpen(now), "no probe in a window the usage report lists as resetting \"\(form)\"")
        }
        // A 5-hour reset more than five hours out is a misreading (no window is that long): no probe on it.
        setUp(now: now, turns: [], reading: ended, cap5h: nil, capWeek: nil)
        takeFable(Probe.parseUsageText("Current session: 12% used · resets Sep 9 at 3am (America/New_York)", now: now), at: now)
        expect(store.state.sessionResets == nil && !windowOpen(now),
               "a 5-hour reset over five hours out let a probe through")
        // One just past (the report floors to the minute) opens nothing either.
        setUp(now: now, turns: [], reading: ended, cap5h: nil, capWeek: nil)
        takeFable(Probe.parseUsageText("Current session: 12% used · resets 9:38pm (America/New_York)", now: now), at: now)
        expect(store.state.sessionResets == nil && !windowOpen(now), "a 5-hour reset just past let a probe through")

        // Just after the Fable week rolled over, a report served from Claude Code's cache (no per-model
        // lines) is not "no separate Fable limit on your plan": the card waits for a reading, even with a
        // no-Fable note left from a cached report earlier in the week. A plan that never had the limit, or a
        // full report listing another model's limit and none for Fable, still says there is none.
        let fableTurn = Turn(key: "synthetic-fable", at: now.addingTimeInterval(-300), project: "synthetic", model: "claude-fable-5-1",
                             session: "synthetic", input: 0, output: 10_000, cacheRead: 0, write5m: 0, write1h: 0, fast: false)
        let cachedReport = "Current session: 3% used · resets 11:30pm (America/New_York)\n"
            + "Current week (all models): 1% used · resets Sep 15 at 9:30pm (America/New_York)"
        let lastWeeksFable = Window(pct: 40, resetsAt: now.addingTimeInterval(-600), at: now.addingTimeInterval(-3600))
        setUp(now: now, turns: [fableTurn], reading: nil, cap5h: nil, capWeek: nil)
        store.state.fable = lastWeeksFable
        store.state.fableNone = now.addingTimeInterval(-1800)
        takeFable(Probe.parseUsageText(cachedReport, now: now), at: now)
        recompute()
        expect(store.state.fableNone == nil && snapshot.fable.map { !$0.noLimit && $0.limit == nil } == true,
               "a cached usage report just after the week rolled over said the plan has no Fable limit")
        takeFable(Probe.parseUsageText(cachedReport + "\nCurrent week (Fable): 2% used · resets Sep 15 at 9:30pm (America/New_York)",
                                       now: now), at: now)
        recompute()
        expect(store.state.fable?.pct == 2 && snapshot.fable?.limit != nil && snapshot.fable?.noLimit == false,
               "the full report after a cached one didn't show the new Fable reading")
        setUp(now: now, turns: [fableTurn], reading: nil, cap5h: nil, capWeek: nil)
        takeFable(Probe.parseUsageText(cachedReport, now: now), at: now)
        recompute()
        expect(snapshot.fable?.noLimit == true, "a plan that never had a Fable limit wasn't said to have none")
        setUp(now: now, turns: [fableTurn], reading: nil, cap5h: nil, capWeek: nil)
        store.state.fable = lastWeeksFable
        takeFable(Probe.parseUsageText(cachedReport + "\nCurrent week (Sonnet only): 2% used · resets Sep 15 at 9:30pm (America/New_York)",
                                       now: now), at: now)
        recompute()
        expect(snapshot.fable?.noLimit == true, "a full report with no Fable line, listing another model's limit, wasn't taken as no limit")
        // Nor is a cached report still being served a day after the week ended: then the plan has none.
        setUp(now: now, turns: [fableTurn], reading: nil, cap5h: nil, capWeek: nil)
        store.state.fable = Window(pct: 40, resetsAt: now.addingTimeInterval(-2 * 86400), at: now.addingTimeInterval(-3 * 86400))
        takeFable(Probe.parseUsageText(cachedReport, now: now), at: now)
        recompute()
        expect(snapshot.fable?.noLimit == true, "two days after the Fable week ended, a report with no Fable line wasn't taken as no limit")

        // A statusline reading taken in while a probe ran is newer than the probe's (dated at its launch), but
        // the probe's own measurement still counts: here it caught an early 5-hour reset (40% to 6%).
        let probedAt = now.addingTimeInterval(-40)
        let tapMeanwhile = ExactReading(at: now.addingTimeInterval(-10), source: "tap",
                                        fiveHour: Window(pct: 40, resetsAt: now.addingTimeInterval(3600), at: now.addingTimeInterval(-10)),
                                        weekly: Window(pct: 50, resetsAt: now.addingTimeInterval(3 * 86400), at: now.addingTimeInterval(-10)))
        let probeReading = ExactReading(at: probedAt, source: "probe",
                                        fiveHour: Window(pct: 6, resetsAt: now.addingTimeInterval(3600)),
                                        weekly: Window(pct: 50.2, resetsAt: now.addingTimeInterval(3 * 86400)))
        setUp(now: now, turns: [], reading: tapMeanwhile, cap5h: nil, capWeek: nil)
        absorb(probeReading)
        let afterProbe = store.state.lastExact
        expect(afterProbe?.fiveHour?.pct == 6 && afterProbe?.fiveHour?.restartedAt != nil,
               "a probe's early reset was thrown away because a statusline reading landed while it ran")
        expect((afterProbe?.fiveHour?.restartedAt ?? .distantFuture) <= probedAt, "an early reset dated after the probe that saw it")
        // The statusline's reading, offered again on the next tick, doesn't undo it.
        absorb(tapMeanwhile)
        expect(store.state.lastExact?.fiveHour?.pct == 6, "the statusline's older number replaced the probe's early reset")
        // An overtaken probe a few points under the statusline's number measured before a climb, not a reset.
        var climbed = tapMeanwhile
        climbed.fiveHour?.pct = 44
        var beforeClimb = probeReading
        beforeClimb.fiveHour?.pct = 40
        setUp(now: now, turns: [], reading: climbed, cap5h: nil, capWeek: nil)
        absorb(beforeClimb)
        expect(store.state.lastExact?.fiveHour?.pct == 44 && store.state.lastExact?.fiveHour?.restartedAt == nil,
               "an overtaken probe's number from before a climb read as an early reset")
        // A probe never replaces a newer probe's reading, nor a statusline reading from after it could have answered.
        var newerProbe = tapMeanwhile
        newerProbe.source = "probe"
        setUp(now: now, turns: [], reading: newerProbe, cap5h: nil, capWeek: nil)
        absorb(probeReading)
        expect(store.state.lastExact?.fiveHour?.pct == 40, "an older probe reading replaced a newer one")
        var longBefore = probeReading
        longBefore.at = now.addingTimeInterval(-200)
        setUp(now: now, turns: [], reading: tapMeanwhile, cap5h: nil, capWeek: nil)
        absorb(longBefore)
        expect(store.state.lastExact?.fiveHour?.pct == 40, "a probe launched long before the held reading replaced it")

        // Fast mode bills double only on the models that have it (1.5, from the live pricing and fast mode pages,
        // Dec 17): Fable 5.2, Mythos 5.2, Opus 5.5 and Opus 5. Opus 4.8 has none, so a "fast" turn on it is billed
        // at its standard rate; 1.4 doubled it.
        func millionOut(_ model: String, fast: Bool) -> Double {
            Pricing.cost(model: model, input: 0, output: 1_000_000, cacheRead: 0, write5m: 0, write1h: 0, fast: fast)
        }
        expect(abs(millionOut("claude-opus-4-8", fast: true) - 25) < 0.001,
               "a fast Opus 4.8 turn costs $\(millionOut("claude-opus-4-8", fast: true)) a million output tokens, not its standard $25")
        expect(abs(millionOut("claude-opus-5-5", fast: true) - 40) < 0.001,
               "a fast Opus 5.5 turn costs $\(millionOut("claude-opus-5-5", fast: true)) a million output tokens, not double its $20")

        // History's week climb counts the cloud sessions (1.5), as the cap it is drawn against does. From this Mac's
        // logs alone, scaled up to the week's %, a week of project threads took its whole shape from the odd turn here.
        // A week four days old at 40% ($100 cap): $15 here in its first hour, $25 in the cloud a day ago. Two days in
        // it stood at 15%, not 40%.
        let climbNow = mark.addingTimeInterval(10 * 86400)
        let climbStart = climbNow.addingTimeInterval(-4 * 86400)
        let heldSpend = cloudSpend
        setUp(now: climbNow, turns: [turn(climbStart.addingTimeInterval(3600), output: 1_000_000)],
              reading: ExactReading(at: climbNow.addingTimeInterval(-60), source: "probe",
                                    weekly: Window(pct: 40, resetsAt: climbNow.addingTimeInterval(3 * 86400),
                                                   at: climbNow.addingTimeInterval(-60))),
              cap5h: nil, capWeek: 100)
        cloudSpend = [CloudSpend(at: climbNow.addingTimeInterval(-86400), from: climbNow.addingTimeInterval(-90000),
                                 seen: climbNow.addingTimeInterval(-86400), session: "synthetic-cloud", title: "Docs pass",
                                 cost: 25, model: nil)]
        recompute()
        let climb = history().weekSeries
        let twoDaysIn = climb.first { $0.at >= climbStart.addingTimeInterval(2 * 86400) }?.pct ?? -1
        expect(abs(twoDaysIn - 15) < 1 && abs((climb.last?.pct ?? -1) - 40) < 0.5,
               "History's week climb left out the cloud sessions (\(Int(twoDaysIn))% two days in, not 15%)")
        cloudSpend = heldSpend
        now = mark
        clock = { now }

        cloudChecks(mark: mark, turn: turn, setUp: setUp, expect: expect)
        signInChecks(mark: mark, turn: turn, setUp: setUp, expect: expect)
        secondPassChecks(mark: mark, turn: turn, setUp: setUp, expect: expect)

        report.lines.append("6. Synthetic: \(ran) checks (early-reset pace and chart, lapsed windows, probe gate, usage report resets, no 5-hour limit, the weekly cap warning, Fable alerts, the cap warning shared in state.json, a row's own model, the credits pace, Fable after a rollover, a probe overtaken by the statusline, fast mode prices, History's week climb with the cloud, cloud sessions, every listing read to its end, cloud spend in Today, the day bars and the Fable line, cloud sessions in Burning now and By model, a sessions list that stopped answering, a cost that fell, advisor calls, the sign-in's end, its notice and alerts, the Sign in again button with a stand-in command, the burn-rate dial (its rate, its busiest quarter-hour, the cloud burning alone and the cloud not read), a signed-out week with an old reading (its card, the Fable card and the menu bar's ~), a failed probe in plain words (the footer and the stalled-readings alert), Sync with no 5-hour limit, cloud spend in the 7-day pace and in History's window peaks, and the clocks after a locale change).")
    }

    /// Cloud sessions (v0.9.26): how the sessions list is booked, and what the booked spend does to the
    /// week's value, the "This week" shares, the estimate between readings and the weekly cap.
    private func cloudChecks(mark: Date, turn: (Date, Int) -> Turn,
                             setUp: (Date, [Turn], ExactReading?, Double?, Double?) -> Void,
                             expect: (Bool, String) -> Void) {
        func near(_ a: Double?, _ b: Double) -> Bool { a.map { abs($0 - b) < 0.01 } ?? false }
        let t0 = mark.addingTimeInterval(2 * 86400)
        let created = t0.addingTimeInterval(-3600)
        func row(_ id: String, _ cost: Double?, updated: Date, local: Bool = false) -> CloudRow {
            CloudRow(id: id, title: "Nightly sweep", cost: cost, createdAt: created, updatedAt: updated,
                     model: "claude-opus-5-5", cwd: nil, local: local)
        }

        // The ledger. A first sighting is booked whole, dated at its last update and spread over its life.
        var book = CloudStore()
        book.take([row("a", 5, updated: t0.addingTimeInterval(-600))], now: t0)
        expect(book.ledger.count == 1 && book.ledger.last.map {
            $0.cost == 5 && $0.at == t0.addingTimeInterval(-600) && $0.from == created
        } == true, "a cloud session's first sighting wasn't booked whole at its last update")
        // Saved and read back (a relaunch), the same listing books nothing.
        if let data = try? JSONCoding.encoder().encode(book),
           let back = try? JSONCoding.decoder().decode(CloudStore.self, from: data) {
            book = back
        } else {
            expect(false, "cloud.json didn't read back what was saved")
        }
        book.take([row("a", 5, updated: t0.addingTimeInterval(-600))], now: t0.addingTimeInterval(300))
        expect(book.ledger.count == 1, "a cloud session's cost was booked twice after a relaunch")
        // A rise with a new update: booked at that update, spread from the read before.
        let t1 = t0.addingTimeInterval(600)
        book.take([row("a", 8, updated: t1.addingTimeInterval(-50))], now: t1)
        expect(book.ledger.count == 2 && book.ledger.last.map {
            near($0.cost, 3) && $0.at == t1.addingTimeInterval(-50) && $0.from == t0.addingTimeInterval(300)
        } == true, "a cloud cost rise wasn't booked at the update that carried it")
        // A rise with no new update: booked at the read.
        book.take([row("a", 8.5, updated: t1.addingTimeInterval(-50))], now: t1.addingTimeInterval(300))
        expect(book.ledger.count == 3 && book.ledger.last.map { near($0.cost, 0.5) && $0.at == t1.addingTimeInterval(300) } == true,
               "a cloud cost rise with no new update wasn't booked at the read")
        // A cost that fell is the new base: nothing booked, and the next rise counts from it.
        book.take([row("a", 2, updated: t1.addingTimeInterval(500))], now: t1.addingTimeInterval(600))
        expect(book.ledger.count == 3, "a cloud cost that fell was booked")
        book.take([row("a", 4, updated: t1.addingTimeInterval(800))], now: t1.addingTimeInterval(900))
        expect(book.ledger.count == 4 && near(book.ledger.last?.cost, 2), "a cloud rise after a fall wasn't counted from the new base")
        // Remote Control work run on this Mac goes to its own ledger (its transcripts are priced here); a row
        // without a cost books nothing.
        book.take([row("rc", 7, updated: t1.addingTimeInterval(1000), local: true), row("x", nil, updated: t1)],
                  now: t1.addingTimeInterval(1200))
        expect(book.ledger.count == 4 && book.rcChild.count == 1 && book.sessions["x"] == nil,
               "a Remote Control session on this Mac, or a row without a cost, reached the cloud ledger")
        expect(near(book.spent(from: created, to: t1.addingTimeInterval(1200)).total, 5 + 3 + 0.5 + 2),
               "the cloud ledger doesn't add up to the rises it booked")
        // Two weeks on the spend goes; the sessions stay, so one coming back isn't booked whole again.
        book.prune(now: t1.addingTimeInterval(15 * 86400))
        expect(book.ledger.isEmpty && book.rcChild.isEmpty && book.sessions["a"] != nil, "old cloud spend wasn't dropped, or its session was")
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        expect(CloudSessions.isLocal(id: "s", tags: ["rc-child"], cwd: nil, bridged: [], home: home)
               && CloudSessions.isLocal(id: "s", tags: [], cwd: home + "/Library", bridged: [], home: home)
               && !CloudSessions.isLocal(id: "s", tags: ["hearth-thread"], cwd: "/home/user/repo", bridged: [], home: home),
               "Remote Control sessions on this Mac and cloud sessions told apart wrongly")

        // The week (cap $100, reading 40%): $15 logged here a day ago; a cloud rise of $10 two hours ago, and
        // $8 spread over the two days around the week's start, half of it this week.
        let now = t0
        let resets = now.addingTimeInterval(3 * 86400)
        let begin = resets.addingTimeInterval(-7 * 86400)
        func entry(_ session: String, _ title: String, _ cost: Double, from: Date, at: Date) -> CloudSpend {
            CloudSpend(at: at, from: from, seen: at, session: session, title: title, cost: cost, model: nil)
        }
        let cloud = [entry("b", "Docs pass", 8, from: begin.addingTimeInterval(-86400), at: begin.addingTimeInterval(86400)),
                     entry("a", "Nightly sweep", 10, from: now.addingTimeInterval(-7200), at: now.addingTimeInterval(-7200))]
        func weekReading(_ pct: Double) -> ExactReading {
            ExactReading(at: now.addingTimeInterval(-60), source: "probe",
                         weekly: Window(pct: pct, resetsAt: resets, at: now.addingTimeInterval(-60)))
        }
        setUp(now, [turn(now.addingTimeInterval(-86400), 1_000_000)], weekReading(40), nil, 100)
        cloudSpend = cloud
        cloudKnown = true
        recompute()
        let v = snapshot.weekValue
        expect(near(v?.cloud, 14), "the week's cloud part is \(v?.cloud ?? -1), not $14 (a span across the week's start counts its share)")
        expect(near(v?.days.reduce(0) { $0 + $1.cloud }, 14), "the days' cloud parts don't add up to the week's")
        let shares = Dictionary(snapshot.weekShares.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        expect(near(shares["Cloud: Nightly sweep"]?.pct, 10) && near(shares["Cloud: Docs pass"]?.pct, 4)
               && shares["Cloud: Docs pass"]?.cloud == true && shares["synthetic"]?.cloud == false,
               "\"This week\" doesn't list the cloud sessions by title at the weekly cap")
        expect(near(v?.elsewhere, 11) && near(v?.total, 40),
               "Other isn't what the weekly % leaves after this Mac and the cloud (\(v?.elsewhere ?? -1), total \(v?.total ?? -1))")
        // The cloud accounting for all of it: no Other, so no "~".
        setUp(now, [turn(now.addingTimeInterval(-86400), 1_000_000)], weekReading(30), nil, 100)
        cloudSpend = cloud
        recompute()
        expect(snapshot.weekValue?.elsewhere == nil && near(snapshot.weekValue?.total, 29),
               "with the cloud accounting for the weekly %, Other is still there")
        // Cloud spend after a reading moves the estimate: $5 is 5 points at this cap.
        setUp(now, [], ExactReading(at: now.addingTimeInterval(-600), source: "probe",
                                    weekly: Window(pct: 40, resetsAt: resets, at: now.addingTimeInterval(-600))), nil, 100)
        cloudSpend = [entry("a", "Nightly sweep", 5, from: now.addingTimeInterval(-120), at: now.addingTimeInterval(-120))]
        recompute()
        expect(near(snapshot.weekly?.pct, 45) && snapshot.weekly?.exact == false,
               "cloud spend since the last reading didn't move the weekly estimate (\(snapshot.weekly?.pct ?? -1)%)")
        // A reading teaches the cap from this Mac's spend and the cloud's: $15 + $15 at 30% is $100, not $50.
        setUp(now, [turn(now.addingTimeInterval(-86400), 1_000_000)], nil, nil, nil)
        cloudSpend = [entry("a", "Nightly sweep", 15, from: now.addingTimeInterval(-3600), at: now.addingTimeInterval(-3600))]
        absorb(ExactReading(at: now, source: "probe", weekly: Window(pct: 30, resetsAt: resets)))
        expect(near(store.state.calibration.capWeek, 100),
               "the weekly cap learned without the cloud spend ($\(store.state.calibration.capWeek ?? -1), not $100)")
        // Turned off: nothing from the cloud anywhere.
        setUp(now, [turn(now.addingTimeInterval(-86400), 1_000_000)], weekReading(40), nil, 100)
        cloudSpend = []
        cloudKnown = false
        recompute()
        expect(snapshot.weekValue?.cloud == nil && !snapshot.weekShares.contains(where: \.cloud),
               "with Cloud sessions off, the cloud still shows")

        cloudPagingChecks(t0: t0, expect: expect)
        cloudTodayChecks(t0: t0, expect: expect)
        cloudNowChecks(t0: t0, expect: expect)
        burnDialChecks(t0: t0, expect: expect)
    }

    /// 1.3: every listing is read to its end. The list is ordered newest-created first and was read 50 rows
    /// deep, so a thread made more than 50 threads ago and still in use was never read again (Nov 19: "Parlay
    /// Builder next steps", 118th of 138, $88.74 unbooked since Oct 26); and project coordinators, in a listing
    /// of their own (`hearth-overview`), were never read at all ($17.72 that week). Run over a made-up list:
    /// 250 project threads in three pages, a coordinator, nothing else.
    private func cloudPagingChecks(t0: Date, expect: (Bool, String) -> Void) {
        func near(_ a: Double?, _ b: Double) -> Bool { a.map { abs($0 - b) < 0.01 } ?? false }
        /// What the made-up list does on a thread page: answers, or fails with a state from `failAt` on;
        /// `endless` never runs out of pages; `stuck` keeps handing the same place to go on from.
        enum Fault: Sendable { case none, fail(page: Int, state: String), endless, stuck }
        let iso = ISO8601DateFormatter()
        let created = iso.string(from: t0.addingTimeInterval(-30 * 86400)), updated = iso.string(from: t0.addingTimeInterval(-600))
        func list(_ fault: Fault) -> CloudSessions.Read? {
            CloudSessions.wait(30) {
                await CloudSessions.read(bridged: [], home: "/nowhere") { query in
                    let tag = query.first { $0.name == "tags" }?.value ?? ""
                    let after = query.first { $0.name == "after_id" }?.value
                    func session(_ id: String, _ cost: Double) -> [String: Any] {
                        ["id": id, "title": id == "overview" ? "Project coordinator" : "Thread \(id)", "tags": [tag],
                         "created_at": created, "updated_at": updated,
                         "external_metadata": ["usage": ["cost_usd": cost], "last_served_model": "claude-opus-5-5"]]
                    }
                    switch tag {
                    case "hearth-thread":
                        // thread-0 is the newest; thread-249, the oldest, is the one still in use.
                        let start = after.flatMap { Int($0.dropFirst("thread-".count)) }.map { $0 + 1 } ?? 0
                        let page = start / 100 + 1
                        if case .fail(let at, let state) = fault, page >= at { return .failure(state) }
                        if case .endless = fault {
                            return .success(["data": [session("thread-\(start)", 1)], "has_more": true, "last_id": "thread-\(start)"])
                        }
                        let end = min(start + 100, 250)
                        let rows = (start..<end).map { session("thread-\($0)", $0 == 249 ? 25 : 1) }
                        if case .stuck = fault {
                            return .success(["data": rows, "has_more": true, "last_id": "thread-99"])
                        }
                        return .success(["data": rows, "has_more": end < 250, "last_id": "thread-\(end - 1)"])
                    case "hearth-overview":
                        return .success(["data": [session("overview", 3)], "has_more": false])
                    default:
                        return .success(["data": [], "has_more": false])
                    }
                }
            }
        }
        let whole = list(.none)
        let threads = whole?.listings.first { $0.tag == "hearth-thread" }
        expect(whole?.state == "ok" && whole?.rows?.count == 251 && threads?.pages == 3 && threads?.rows == 250 && threads?.capped == false,
               "a listing of 250 sessions wasn't read to its end (\(whole?.rows?.count ?? -1) rows in \(threads?.pages ?? -1) pages)")
        expect(whole?.rows?.contains { $0.id == "overview" && $0.cost == 3 && !$0.local } == true,
               "the project coordinators' listing (hearth-overview) wasn't read")
        // The thread past the first page, known at $10 nine days ago: only its rise is booked, at its update,
        // spread over the nine days it went unread, so a week that began two days ago takes its share, not $15.
        var book = CloudStore()
        let lastSeen = t0.addingTimeInterval(-9 * 86400)
        book.sessions["thread-249"] = CloudSession(id: "thread-249", title: "Thread thread-249", cost: 10,
                                                   createdAt: t0.addingTimeInterval(-30 * 86400), updatedAt: lastSeen,
                                                   model: "claude-opus-5-5", cwd: nil, seenAt: lastSeen, local: false)
        book.take(whole?.rows ?? [], now: t0)
        let rise = book.ledger.filter { $0.session == "thread-249" }
        let span = t0.addingTimeInterval(-600).timeIntervalSince(lastSeen)
        expect(rise.count == 1 && near(rise.first?.cost, 15) && rise.first?.from == lastSeen
               && near(rise.first?.share(from: t0.addingTimeInterval(-2 * 86400), to: t0), 15 * (2 * 86400 - 600) / span),
               "a thread past the first page, known at an old cost, wasn't booked as its rise alone spread over the gap "
               + "(\(rise.count) entries, $\(rise.first?.cost ?? -1))")
        // A coordinator never seen before is booked whole over its own life, like any first sighting.
        expect(book.ledger.contains { $0.session == "overview" && near($0.cost, 3) }, "a project coordinator's cost wasn't booked")
        // A later page that fails: the rows already answered stand (they are true), the read says so, and
        // nothing is booked for the pages unread. A sign-out or a 429 anywhere stops the read with nothing.
        let broken = list(.fail(page: 2, state: "error"))
        expect(broken?.state == "error" && broken?.rows?.count == 101 && broken?.rows?.contains { $0.id == "thread-249" } == false,
               "a failed second page didn't keep the first page's rows alone (\(broken?.state ?? "nil"), \(broken?.rows?.count ?? -1) rows)")
        var unread = CloudStore()
        unread.sessions["thread-249"] = book.sessions["thread-249"].map { var s = $0; s.cost = 10; return s }
        unread.take(broken?.rows ?? [], now: t0)
        expect(!unread.ledger.contains { $0.session == "thread-249" } && unread.sessions["thread-249"]?.cost == 10,
               "a session on a page that failed was booked or re-based")
        expect(list(.fail(page: 3, state: "rate_limited")).map { $0.state == "rate_limited" && $0.rows == nil } == true,
               "a 429 on a later page didn't stop the read with nothing")
        expect(list(.fail(page: 2, state: "signed_out")).map { $0.state == "signed_out" && $0.rows == nil } == true,
               "a sign-out on a later page didn't stop the read with nothing")
        // A list that never ends stops at the page ceiling and says so; one that hands back the same place
        // to go on from stops there.
        let endless = list(.endless)?.listings.first { $0.tag == "hearth-thread" }
        expect(endless?.pages == CloudSessions.maxPages && endless?.capped == true,
               "an endless listing wasn't cut at the page ceiling (\(endless?.pages ?? -1) pages)")
        let stuck = list(.stuck)?.listings.first { $0.tag == "hearth-thread" }
        expect(stuck?.pages == 2 && stuck?.capped == false, "a listing whose cursor doesn't move was read \(stuck?.pages ?? -1) times")
    }

    /// 1.3: Today, the 7 day bars and the Fable card's line count the cloud sessions with this Mac. They counted
    /// this Mac alone, so a day spent in project threads read as almost nothing (Nov 19: "Today $3.10", "This
    /// Mac: <1% of the week ($2.46)" beside $52 of cloud sessions that day). With Cloud sessions off, as before.
    private func cloudTodayChecks(t0: Date, expect: (Bool, String) -> Void) {
        func near(_ a: Double?, _ b: Double) -> Bool { a.map { abs($0 - b) < 0.01 } ?? false }
        // 6 PM local, so "today" and "yesterday" are the same whatever the time zone.
        let dayStart = Calendar.current.startOfDay(for: t0)
        let now = dayStart.addingTimeInterval(18 * 3600)
        let resets = now.addingTimeInterval(3 * 86400)
        func entry(_ session: String, _ title: String, _ cost: Double, _ model: String?, from: TimeInterval, at: TimeInterval) -> CloudSpend {
            CloudSpend(at: dayStart.addingTimeInterval(at), from: dayStart.addingTimeInterval(from), seen: now, session: session,
                       title: title, cost: cost, model: model)
        }
        // A Fable thread's $12 this afternoon; a coordinator's $4 over the 12 hours around midnight (half of it
        // today); a Fable thread's $5 yesterday noon; one with no model, $1 today.
        let cloud = [entry("c", "Old Fable thread", 5, "claude-fable-5-2", from: -12 * 3600, at: -11 * 3600),
                     entry("b", "Project coordinator", 4, "claude-opus-5-5", from: -6 * 3600, at: 6 * 3600),
                     entry("a", "Fable thread", 12, "claude-fable-5-2", from: 15 * 3600, at: 16 * 3600),
                     entry("d", "Unknown model", 1, nil, from: 17 * 3600, at: 17 * 3600)]
        // This Mac today: $15 on Sonnet 4.5 and $4 on Fable 5.2.
        let mac = [Turn(key: "synthetic-today-sonnet", at: now.addingTimeInterval(-3 * 3600), project: "synthetic", model: "claude-sonnet-4-5",
                        session: "synthetic", input: 0, output: 1_000_000, cacheRead: 0, write5m: 0, write1h: 0, fast: false),
                   Turn(key: "synthetic-today-fable", at: now.addingTimeInterval(-2 * 3600), project: "synthetic", model: "claude-fable-5-2",
                        session: "synthetic", input: 0, output: 100_000, cacheRead: 0, write5m: 0, write1h: 0, fast: false)]
        func setUp(cloudOn: Bool) {
            clock = { now }
            turns = mac
            var state = PersistedState()
            state.lastExact = ExactReading(at: now.addingTimeInterval(-60), source: "probe",
                                           weekly: Window(pct: 40, resetsAt: resets, at: now.addingTimeInterval(-60)))
            state.calibration.capWeek = 100
            state.fiveHourGoneSince = now.addingTimeInterval(-86400)
            store.state = state
            cloudSpend = cloudOn ? cloud : []
            cloudKnown = cloudOn
            recompute()
        }
        setUp(cloudOn: true)
        var s = snapshot
        expect(near(s.todayCloud, 15) && near(s.todayCost, 34),
               "Today doesn't count today's cloud sessions with this Mac ($\(s.todayCost) with $\(s.todayCloud) of cloud, not $34 with $15)")
        var rows = Dictionary(s.projects.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        expect(near(rows["Cloud: Fable thread"]?.cost, 12) && rows["Cloud: Fable thread"]?.cloud == true
               && near(rows["Cloud: Project coordinator"]?.cost, 2) && rows["Cloud: Old Fable thread"] == nil
               && near(rows["synthetic"]?.cost, 19) && rows["synthetic"]?.cloud == false && s.projects.first?.id == "synthetic",
               "Today doesn't list today's cloud sessions by title beside this Mac's projects")
        var models = Dictionary(s.models.map { ($0.id, $0.cost) }, uniquingKeysWith: { a, _ in a })
        expect(near(models[Fmt.model("claude-fable-5-2")], 16) && near(models[Fmt.model("claude-opus-5-5")], 2)
               && near(models[Fmt.model("claude-sonnet-4-5")], 15),
               "Today's models don't count the cloud sessions by their model")
        expect(s.todayTokens == mac.reduce(0) { $0 + $1.tokens }, "Today's tokens aren't this Mac's alone")
        expect(s.daily.count == 7 && near(s.daily.last?.cost, 34) && near(s.daily.last?.cloud, 15)
               && near(s.daily.dropLast().last?.cost, 7) && near(s.daily.dropLast().last?.cloud, 7),
               "the day bars don't count each day's cloud spend (today $\(s.daily.last?.cost ?? -1), yesterday $\(s.daily.dropLast().last?.cost ?? -1))")
        // Fable: this Mac's $4 and the Fable threads' $12 and $5 this week; not the coordinator on Opus.
        var f = s.fable
        expect(f?.cloud == true && near(f?.weekCost, 21) && near(f?.weekCloud, 17) && near(f?.weekPts, 21) && near(f?.todayCost, 16),
               "the Fable card doesn't count cloud sessions on Fable (week $\(f?.weekCost ?? -1), today $\(f?.todayCost ?? -1))")
        var line = f.flatMap { FableCard(f: $0).line }
        expect(line == "This Mac + cloud: ~21% of the week ($21.00)", "the Fable line with cloud sessions reads \"\(line ?? "nothing")\"")

        // Cloud sessions off: all of it this Mac alone, worded as before.
        setUp(cloudOn: false)
        s = snapshot
        rows = Dictionary(s.projects.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        models = Dictionary(s.models.map { ($0.id, $0.cost) }, uniquingKeysWith: { a, _ in a })
        f = s.fable
        line = f.flatMap { FableCard(f: $0).line }
        expect(s.todayCloud == 0 && near(s.todayCost, 19) && rows.count == 1 && !s.projects.contains(where: \.cloud)
               && near(models[Fmt.model("claude-fable-5-2")], 4) && near(s.daily.last?.cost, 19) && s.daily.last?.cloud == 0
               && near(s.daily.dropLast().last?.cost, 0),
               "with Cloud sessions off, Today or the day bars still count the cloud")
        expect(f?.cloud == false && near(f?.weekCost, 4) && f?.weekCloud == 0 && near(f?.todayCost, 4)
               && line == "This Mac: ~4% of the week ($4.00)",
               "with Cloud sessions off, the Fable line reads \"\(line ?? "nothing")\"")
    }

    /// 1.5: the burn-rate dial (`Meter.burnRate`, `BurnRate`). The last 15 minutes as a rate, this Mac and the
    /// cloud sessions together; tokens for this Mac alone (the sessions list has none); a full dial is the busiest
    /// whole quarter-hour of the last 7 days, which the quarter now under way isn't part of; and a cloud that
    /// burns alone, or isn't read, never leaves the dial looking idle without saying why.
    private func burnDialChecks(t0: Date, expect: (Bool, String) -> Void) {
        func near(_ a: Double?, _ b: Double, within: Double = 0.01) -> Bool { a.map { abs($0 - b) < within } ?? false }
        // Ten minutes into a quarter-hour on the clock.
        let quarter = Date(timeIntervalSince1970: (t0.timeIntervalSince1970 / 900).rounded(.down) * 900)
        let now = quarter.addingTimeInterval(600)
        let resets = now.addingTimeInterval(3 * 86400)
        func turn(_ key: String, at: TimeInterval, output: Int) -> Turn {
            Turn(key: "synthetic-dial-\(key)", at: now.addingTimeInterval(at), project: "synthetic", model: "claude-sonnet-4-5",
                 session: "synthetic", input: 0, output: output, cacheRead: 0, write5m: 0, write1h: 0, fast: false)
        }
        func entry(_ session: String, _ cost: Double, from: Date, at: Date) -> CloudSpend {
            CloudSpend(at: at, from: from, seen: at, session: session, title: "Thread \(session)", cost: cost, model: "claude-opus-5-5")
        }
        // This Mac (Sonnet 4.5, $15 a million output tokens): $75 eight days ago, outside the 7 days; $15 in the
        // quarter that ended an hour before this one began; $1.50 two minutes ago.
        let old = turn("old", at: -8 * 86400, output: 5_000_000)
        let busy = turn("busy", at: quarter.addingTimeInterval(-3900).timeIntervalSince(now), output: 1_000_000)
        let recent = turn("recent", at: -120, output: 100_000)
        // The cloud, sorted by when each was booked: $20 spread evenly over the busy quarter and the one before
        // it ($10 each, so the busy quarter holds $25: $100/hr); $12 inside one quarter of its own ($48/hr);
        // $3 inside the last ten minutes.
        let cloud = [entry("c", 20, from: quarter.addingTimeInterval(-5400), at: quarter.addingTimeInterval(-3600)),
                     entry("b", 12, from: quarter.addingTimeInterval(-1800), at: quarter.addingTimeInterval(-900)),
                     entry("a", 3, from: now.addingTimeInterval(-600), at: now.addingTimeInterval(-300))]
        func setUp(_ made: [Turn], _ spend: [CloudSpend], readAgo: TimeInterval? = 60) {
            clock = { now }
            turns = made
            var state = PersistedState()
            state.lastExact = ExactReading(at: now.addingTimeInterval(-60), source: "probe",
                                           weekly: Window(pct: 40, resetsAt: resets, at: now.addingTimeInterval(-60)))
            state.calibration.capWeek = 100
            state.fiveHourGoneSince = now.addingTimeInterval(-86400)
            store.state = state
            cloudSpend = spend
            cloudKnown = readAgo != nil
            cloudReadAt = readAgo.map { now.addingTimeInterval(-$0) }
            recompute()
        }

        // $1.50 here and $3 in the cloud in 15 minutes: $18/hr, $12 of it cloud, 18% of the week an hour at a
        // $100 cap; 100k tokens in 15 minutes on this Mac. A full dial is the busy quarter's $100/hr.
        setUp([old, busy, recent], cloud)
        var r = snapshot.burnRate
        expect(near(r.perHour, 18) && near(r.cloudPerHour, 12) && near(r.macPerHour, 6) && near(r.pctPerHour, 18)
               && near(r.macTokensPerMinute, 100_000.0 / 15, within: 1),
               "the dial's rate is $\(r.perHour)/hr ($\(r.cloudPerHour) cloud, \(r.macTokensPerMinute) tok/min), not $18/hr ($12 cloud, 6,667 tok/min)")
        expect(near(r.peakPerHour, 100),
               "the busiest quarter-hour of the last 7 days is $\(r.peakPerHour)/hr, not $100/hr")
        expect(near(r.fullPerHour, 100) && near(r.fraction, 0.18) && !r.atFloor && r.cloud == .counted,
               "the needle is at \(r.fraction) of $\(r.fullPerHour)/hr, not 0.18 of $100/hr")
        // Tokens are named as this Mac's and the cloud's part is dollars: no token count is made up for the cloud.
        expect(BurnWords.parts(r) == "\(BurnWords.tokens(r.macTokensPerMinute)) tok/min this Mac · \(Fmt.dollars(12))/hr cloud",
               "the dial's line reads \"\(BurnWords.parts(r))\"")

        // Busier right now than any quarter of the week ($30 more a minute ago, $138/hr): the needle is at the
        // end and a full dial is this rate; the quarter under way still isn't the week's busiest.
        setUp([old, busy, recent, turn("burst", at: -60, output: 2_000_000)], cloud)
        r = snapshot.burnRate
        expect(near(r.perHour, 138) && near(r.peakPerHour, 100) && near(r.fullPerHour, 138) && near(r.fraction, 1),
               "a rate over the week's busiest ($\(r.perHour)/hr against $\(r.peakPerHour)/hr) leaves the needle at \(r.fraction)")

        // The cloud burning alone: the needle is off its rest and the line says where the burn is.
        setUp([old, busy], cloud)
        r = snapshot.burnRate
        expect(near(r.perHour, 12) && r.macTokensPerMinute == 0 && near(r.fraction, 0.12) && !BurnWords.quiet(r)
               && BurnWords.parts(r) == "\(Fmt.dollars(12))/hr cloud · this Mac quiet",
               "with only the cloud burning the dial reads \(r.fraction), \"\(BurnWords.parts(r))\"")

        // The sessions list not answering for three hours: said on the dial, not shown as a cloud at rest.
        setUp([old, busy, recent], Array(cloud.prefix(2)), readAgo: 3 * 3600)
        r = snapshot.burnRate
        expect(r.cloud == .notRead && BurnWords.parts(r).hasSuffix("this Mac · cloud not read"),
               "with the cloud not read the dial reads \"\(BurnWords.parts(r))\"")
        expect(BurnRate.Cloud.state(on: false, known: true, gap: false) == .off
               && BurnRate.Cloud.state(on: true, known: false, gap: false) == .notRead
               && BurnRate.Cloud.state(on: true, known: true, gap: true) == .notRead,
               "the dial's cloud state is wrong for the setting off, a list never read or one that stopped answering")

        // Nothing in the last 7 days: the needle at rest, a full dial at its floor, and said so.
        setUp([old], [])
        r = snapshot.burnRate
        expect(r.perHour == 0 && r.fraction == 0 && r.atFloor && r.fullPerHour == BurnRate.floorPerHour && BurnWords.quiet(r)
               && BurnWords.parts(r) == "Nothing in the last 15 minutes",
               "an idle week's dial isn't at rest on its floor (\(r.fraction) of $\(r.fullPerHour)/hr, \"\(BurnWords.parts(r))\")")
    }

    /// 1.4: what the meter does when most of the day is in the cloud and it can't say so. Cloud sessions whose
    /// cost rose in the last 15 minutes are Burning now rows (Dec 9: nothing burning beside $40 of cloud that
    /// day); History's By model counts them; a sessions list that has stopped answering is said, and the Fable
    /// line stops claiming the cloud; a cost that fell is noted; and an advisor call inside a turn is counted
    /// (473 of them, $537, went uncounted from Oct 7 to Dec 8).
    private func cloudNowChecks(t0: Date, expect: (Bool, String) -> Void) {
        func near(_ a: Double?, _ b: Double, within: Double = 0.01) -> Bool { a.map { abs($0 - b) < within } ?? false }
        let now = t0
        let resets = now.addingTimeInterval(3 * 86400)
        func entry(_ session: String, _ title: String, _ cost: Double, _ model: String?, from: TimeInterval, at: TimeInterval) -> CloudSpend {
            CloudSpend(at: now.addingTimeInterval(at), from: now.addingTimeInterval(from), seen: now, session: session,
                       title: title, cost: cost, model: model)
        }
        // "Old thread": $50 two hours ago. "Fable thread": $2 then $1 in the last ten minutes. "Catch-up": $100
        // spread over ten days, no model named. "Coordinator": $4 over the last half hour, half of it in the
        // last 15 minutes. Sorted by when each was booked, as the meter holds them.
        let cloud = [entry("z", "Old thread", 50, "claude-opus-5-5", from: -3 * 3600, at: -2 * 3600),
                     entry("a", "Fable thread", 2, "claude-fable-5-2", from: -600, at: -300),
                     entry("s", "Catch-up", 100, nil, from: -10 * 86400, at: -60),
                     entry("a", "Fable thread", 1, "claude-fable-5-2", from: -300, at: -60),
                     entry("b", "Coordinator", 4, "claude-opus-5-5", from: -1800, at: 0)]
        // This Mac: $1.50 on Sonnet 4.5 two minutes ago.
        let mac = [Turn(key: "synthetic-now", at: now.addingTimeInterval(-120), project: "synthetic", model: "claude-sonnet-4-5",
                        session: "synthetic", input: 0, output: 100_000, cacheRead: 0, write5m: 0, write1h: 0, fast: false)]
        func setUp(_ spend: [CloudSpend], known: Bool, readAgo: TimeInterval?, turns made: [Turn]? = nil) {
            clock = { now }
            turns = made ?? mac
            var state = PersistedState()
            state.lastExact = ExactReading(at: now.addingTimeInterval(-60), source: "probe",
                                           weekly: Window(pct: 40, resetsAt: resets, at: now.addingTimeInterval(-60)))
            state.calibration.capWeek = 100
            state.fiveHourGoneSince = now.addingTimeInterval(-86400)
            store.state = state
            cloudSpend = spend
            cloudKnown = known
            cloudReadAt = readAgo.map { now.addingTimeInterval(-$0) }
            recompute()
        }

        // Burning now: the Fable thread at $12/hr, the coordinator at $8/hr (its last 15 minutes' half), this
        // Mac's session at $6/hr. Not the old thread, nor the catch-up (10 cents of it fall in the 15 minutes).
        setUp(cloud, known: true, readAgo: 60)
        var rows = snapshot.burning
        expect(rows.map(\.id) == ["cloud:a", "cloud:b", "synthetic"],
               "Burning now with two cloud sessions spending lists \(rows.map(\.id))")
        expect(rows.first.map { $0.cloud && $0.name == "Fable thread" && $0.model == Fmt.model("claude-fable-5-2")
                   && near($0.perHour, 12) && near($0.pctPerHour, 12) } == true
               && rows.dropFirst().first.map { $0.cloud && near($0.perHour, 8) } == true
               && rows.last?.cloud == false,
               "a cloud session in Burning now isn't marked, named or priced from the last 15 minutes ($\(rows.first?.perHour ?? -1)/hr)")
        expect(!snapshot.cooling.contains { $0.id.hasPrefix("cloud:") } && !snapshot.runaways.contains { $0.id.hasPrefix("cloud:") },
               "a cloud session reached Going cold or the runaways")
        // By model in History counts the cloud by the model each rise was booked under; the rise with no model
        // named is in the week's cloud part but not in this list.
        var v = snapshot.weekValue
        let models = Dictionary((v?.models ?? []).map { ($0.id, $0.cost) }, uniquingKeysWith: { a, _ in a })
        expect(v?.modelsCloud == true && near(models[Fmt.model("claude-opus-5-5")], 54) && near(models[Fmt.model("claude-fable-5-2")], 3)
               && near(models[Fmt.model("claude-sonnet-4-5")], 1.5),
               "History's By model doesn't count the cloud sessions by model (\(models))")
        expect((v?.cloud ?? 0) > 57 + 39 && near(v?.models.reduce(0) { $0 + $1.cost }, 58.5),
               "a cloud rise with no model named was put under a model, or left out of the week's cloud part")
        // Off: no cloud rows, and By model is this Mac's alone, said so.
        setUp([], known: false, readAgo: nil)
        rows = snapshot.burning
        v = snapshot.weekValue
        expect(rows.map(\.id) == ["synthetic"] && v?.modelsCloud == false && v?.models.count == 1,
               "with Cloud sessions off, Burning now or By model still count the cloud")

        // The sessions list read three hours ago and not since: said, from when. Read ten minutes ago: not said.
        setUp(cloud, known: true, readAgo: 3 * 3600)
        expect(snapshot.cloudGap == now.addingTimeInterval(-3 * 3600) && snapshot.fable?.cloudGap == true,
               "a sessions list that hasn't answered for three hours isn't said (\(snapshot.cloudGap.map { "\($0)" } ?? "nothing"))")
        // Cloud Fable dollars are in the week's number, so the line still says so.
        var line = snapshot.fable.flatMap { FableCard(f: $0).line }
        expect(line?.hasPrefix("This Mac + cloud:") == true, "with cloud Fable spend this week, the Fable line reads \"\(line ?? "nothing")\"")
        // None in it (this Mac's Fable turn alone): the line says "This Mac", which is all it counts.
        let fableTurn = Turn(key: "synthetic-now-fable", at: now.addingTimeInterval(-3600), project: "synthetic", model: "claude-fable-5-2",
                             session: "synthetic", input: 0, output: 100_000, cacheRead: 0, write5m: 0, write1h: 0, fast: false)
        setUp([cloud[0]], known: true, readAgo: 3 * 3600, turns: [fableTurn])
        line = snapshot.fable.flatMap { FableCard(f: $0).line }
        expect(line?.hasPrefix("This Mac:") == true, "with the sessions list not answering and no cloud Fable spend, the Fable line reads \"\(line ?? "nothing")\"")
        setUp(cloud, known: true, readAgo: 600)
        expect(snapshot.cloudGap == nil && snapshot.fable?.cloudGap == false, "a sessions list read ten minutes ago is said to have stopped")

        // A cost that fell: booked nowhere (as before), and noted with both figures; it reads back from cloud.json.
        var book = CloudStore()
        let created = now.addingTimeInterval(-3600)
        func row(_ cost: Double, updated: TimeInterval) -> CloudRow {
            CloudRow(id: "f", title: "Falling", cost: cost, createdAt: created, updatedAt: now.addingTimeInterval(updated),
                     model: "claude-opus-5-5", cwd: nil, local: false)
        }
        book.take([row(8, updated: -900)], now: now.addingTimeInterval(-600))
        book.take([row(5, updated: -300)], now: now)
        expect(book.ledger.count == 1 && book.falls.count == 1 && near(book.falls.first?.was, 8) && near(book.falls.first?.now, 5),
               "a cloud cost that fell wasn't noted (\(book.falls.count) falls)")
        let back = (try? JSONCoding.encoder().encode(book)).flatMap { try? JSONCoding.decoder().decode(CloudStore.self, from: $0) }
        expect(back?.falls.count == 1, "a noted fall didn't read back from cloud.json")

        // An advisor call inside a turn: a turn of its own under the same session, at the advisor's model and
        // price, marked as a helper's, beside the turn's own unchanged. As Claude Code 2.1.x writes it.
        func logged(_ usage: String) -> Data {
            Data(#"{"parentUuid":null,"type":"assistant","timestamp":"2001-09-09T01:46:40.000Z","requestId":"req_synthetic","sessionId":"synthetic","cwd":"/nowhere/synthetic","isSidechain":false,"message":{"id":"msg_synthetic","model":"claude-sonnet-5-5","usage":\#(usage)}}"#.utf8)
        }
        let own = #""input_tokens":4,"output_tokens":4378,"cache_read_input_tokens":321043,"cache_creation_input_tokens":7542,"cache_creation":{"ephemeral_1h_input_tokens":1387,"ephemeral_5m_input_tokens":6155}"#
        let parts = #"[{"input_tokens":2,"output_tokens":4101,"cache_read_input_tokens":159828,"cache_creation_input_tokens":1387,"cache_creation":{"ephemeral_5m_input_tokens":0,"ephemeral_1h_input_tokens":1387},"type":"message"},"#
            + #"{"input_tokens":158075,"output_tokens":8013,"cache_read_input_tokens":0,"cache_creation_input_tokens":0,"type":"advisor_message","model":"claude-opus-5-5"},"#
            + #"{"input_tokens":2,"output_tokens":277,"cache_read_input_tokens":161215,"cache_creation_input_tokens":6155,"cache_creation":{"ephemeral_5m_input_tokens":6155,"ephemeral_1h_input_tokens":0},"type":"message"}]"#
        let index = LogIndex()
        let plain = index.parseTurns(logged("{\(own)}"), sidechain: false)
        let advised = index.parseTurns(logged("{\(own),\"iterations\":\(parts)}"), sidechain: false)
        let advisorCost = Pricing.cost(model: "claude-opus-5-5", input: 158_075, output: 8_013, cacheRead: 0, write5m: 0, write1h: 0, fast: false)
        expect(plain?.count == 1 && advised?.count == 2 && near(advised?.first?.cost, plain?.first?.cost ?? -1, within: 1e-9),
               "an advisor call changed the turn's own cost, or wasn't a turn of its own (\(advised?.count ?? -1) turns)")
        expect(advised?.last.map { $0.model == "claude-opus-5-5" && $0.sidechain && $0.session == "synthetic" && advisorCost > 0.5
                   && abs($0.cost - advisorCost) < 1e-9 && $0.key != advised?.first?.key } == true,
               "an advisor call isn't priced at its own model under the same session ($\(advised?.last?.cost ?? -1), not $\(advisorCost))")
        // Totals left at zero (older versions): the session's own iterations stand in, not the advisor's.
        let zeroed = index.parseTurns(logged("{\"input_tokens\":0,\"output_tokens\":0,\"iterations\":\(parts)}"), sidechain: false)
        expect(zeroed?.count == 2 && zeroed?.first.map { $0.input == 4 && $0.output == 4378 } == true,
               "with the totals at zero, an advisor's tokens were added to the turn's own (\(zeroed?.first?.input ?? -1) in)")
    }

    /// 1.4: Claude Code's sign-in. Anthropic ends one about a month after it is made; on Nov 24, 2026 it did,
    /// nothing said so, and for 16 days the dropdown showed this Mac's few dollars as everything. Checked here:
    /// the keychain record's dates are read (and no more), the notice and alerts come ahead of time and at the
    /// end, once each; a signed-out meter shows no guess; and the "Sign in again" button's run, with a stand-in
    /// for the command: this meter has no real one to start (`SignInRunner.launch` is set only by the running app).
    private func signInChecks(mark: Date, turn: (Date, Int) -> Turn,
                              setUp: (Date, [Turn], ExactReading?, Double?, Double?) -> Void,
                              expect: (Bool, String) -> Void) {
        let now = mark
        let day = 86400.0
        defer {
            signInRunner.launch = nil
            signInRunner.reset()
        }

        // The record, as Claude Code keeps it (made-up values): signed in, with when the sign-in ends.
        func ms(_ t: TimeInterval) -> Int { Int(now.addingTimeInterval(t).timeIntervalSince1970 * 1000) }
        let live = #"{"claudeAiOauth":{"accessToken":"made-up-for-the-replay","refreshToken":"made-up","expiresAt":\#(ms(3600)),"refreshTokenExpiresAt":\#(ms(20 * day)),"scopes":["user:inference"]}}"#
        let ended = #"{"claudeAiOauth":{"accessToken":"","refreshToken":"","expiresAt":0,"refreshTokenExpiresAt":\#(ms(-day)),"loginEnded":"time_limit"}}"#
        let parsed = Credentials.parse(live)
        expect(parsed.status == Credentials.Status(signedIn: true, ends: now.addingTimeInterval(20 * day), ended: nil)
               && parsed.expires == now.addingTimeInterval(3600),
               "the sign-in's end wasn't read from the keychain record (\(parsed.status?.ends.map { "\($0)" } ?? "nothing"))")
        let gone = Credentials.parse(ended)
        expect(gone.token == nil && gone.status == Credentials.Status(signedIn: false, ends: now.addingTimeInterval(-day), ended: "time_limit"),
               "a record Claude Code cleared at the time limit doesn't read as signed out since then")
        expect(Credentials.parse("{}").status?.signedIn == false && Credentials.parse("not json").status == nil,
               "a record with no sign-in, or one that won't read, was taken as signed in or signed out wrongly")

        func alerts() -> [String] {
            var keys: [String] = []
            let notifier = Notifier(store: store) { keys.append($0) }
            notifier.check(snapshot, now: now, post: true)
            return keys.filter { $0.hasPrefix(Notifier.signIn + "|") }
        }
        func signedIn(_ ends: TimeInterval) -> Credentials.Status { .init(signedIn: true, ends: now.addingTimeInterval(ends), ended: nil) }
        let reading = ExactReading(at: now.addingTimeInterval(-60), source: "probe",
                                   weekly: Window(pct: 40, resetsAt: now.addingTimeInterval(3 * day), at: now.addingTimeInterval(-60)))

        // Ten days out: nothing to say, nothing sent.
        setUp(now, [], reading, nil, 100)
        takeSignIn(signedIn(10 * day), at: now)
        expect(snapshot.signIn.phase == .fine && !snapshot.signIn.visible && alerts().isEmpty,
               "a sign-in ten days from its end raised a notice or an alert")
        // Five days out, two before the first day it can end: the gray line with its button, one alert, not twice.
        takeSignIn(signedIn(5 * day), at: now)
        var v = snapshot.signIn
        expect(v.phase == .soon && v.visible && !v.alarm && v.action == .start && v.title.hasPrefix("Sign-in ends between "),
               "five days from its end the sign-in notice reads \"\(v.title)\" (\(v.phase))")
        var sent = alerts()
        expect(sent.count == 1 && sent.first?.hasSuffix("|soon") == true && alerts().isEmpty,
               "the ahead-of-time sign-in alert went out \(sent.count) times, then again")
        // Two days out: it can end any day now; one more alert.
        takeSignIn(signedIn(2 * day), at: now)
        v = snapshot.signIn
        sent = alerts()
        expect(v.phase == .anyDay && !v.alarm && v.title == "Sign-in can end any day now" && sent.contains { $0.hasSuffix("|anyday") }
               && alerts().isEmpty,
               "two days from its end the sign-in notice or alert is wrong (\"\(v.title)\", \(sent))")

        // Ended a day ago, by the record's word alone (no probe has failed: none runs with no window open). The
        // red notice says since when and what to run; the weekly card, its last reading two days old, shows no
        // guess; one alert, and not again on the next tick. $1.50 spent here since that reading (1.5 points of
        // the $100 cap) makes the card an estimate by this case's own turns: with $0.15 it was one only through
        // the cloud spend the checks before it had left in the meter, and 1.5's dial checks, which now run last
        // and leave none, turned it into a FAIL on a meter that was fine.
        cloudSpend = []
        cloudKnown = false
        cloudReadAt = nil
        setUp(now, [turn(now.addingTimeInterval(-3600), 100_000)],
              ExactReading(at: now.addingTimeInterval(-2 * day), source: "probe",
                           weekly: Window(pct: 40, resetsAt: now.addingTimeInterval(3 * day), at: now.addingTimeInterval(-2 * day))),
              nil, 100)
        takeSignIn(.init(signedIn: false, ends: now.addingTimeInterval(-day), ended: "time_limit"), at: now)
        v = snapshot.signIn
        expect(v.phase == .out && v.alarm && v.since == now.addingTimeInterval(-day) && v.action == .start
               && v.title == "Claude Code is signed out" && v.detail.contains(SignInView.command) && v.detail.contains("Since "),
               "signed out, the notice reads \"\(v.title)\": \(v.detail)")
        expect(snapshot.weekly?.blind == true, "signed out by the keychain's word, the weekly card still shows a guess")
        // Once a probe has failed signed out too, the footer's probe line doesn't repeat what the notice says.
        store.state.probeError = "Claude Code is signed out; run claude /login"
        recompute()
        expect(snapshot.probeStatus == nil && snapshot.signIn.phase == .out, "a sign-out is still repeated in the footer's probe line")
        sent = alerts()
        expect(sent.count == 1 && sent.first?.hasSuffix("|out") == true && alerts().isEmpty,
               "the signed-out alert went out \(sent.count) times, then \(alerts().count) more")
        // A sign-in whose end has passed is signed out, whatever the record's flag still says (and with no
        // probe having said so).
        store.state.probeError = nil
        takeSignIn(signedIn(-60), at: now)
        expect(snapshot.signIn.phase == .out, "a sign-in past its end wasn't taken as signed out")

        // The button. This meter has no command to run, so pressing it starts nothing.
        expect(signInRunner.launch == nil, "the replay's meter could start a real sign-in")
        signInAgain()
        expect({ if case .failed = signInRunner.run { return true } else { return false } }(), "Sign in again did something with no command set")
        // With a stand-in: one press starts it once, and the notice waits, with Cancel.
        var launches = 0, stops = 0
        var answer: (@MainActor (SignInRunner.Result) -> Void)?
        signInRunner.launch = { done in
            launches += 1
            answer = done
            return { stops += 1 }
        }
        signInAgain()
        signInAgain()
        v = snapshot.signIn
        expect(launches == 1 && v.title == "Waiting for you to finish in the browser…" && v.action == .cancel && !v.alarm,
               "Sign in again started \(launches) sign-ins, saying \"\(v.title)\"")
        // Cancel stops the command; its late answer changes nothing.
        cancelSignIn()
        answer?(.success)
        expect(stops == 1 && signInRunner.run == .idle && snapshot.signIn.title == "Claude Code is signed out",
               "Cancel didn't stop the sign-in, or its late answer was taken (\(signInRunner.run))")
        // Five minutes with no answer: stopped, and said so, with Try again.
        signInAgain()
        signInRunner.tick(now: now.addingTimeInterval(SignInRunner.timeout - 5))
        expect({ if case .waiting = signInRunner.run { return true } else { return false } }(), "a sign-in was given up before its 5 minutes")
        signInRunner.tick(now: now.addingTimeInterval(SignInRunner.timeout + 5))
        v = snapshot.signIn
        expect(stops == 2 && v.title == "Sign-in didn't finish: try again" && v.action == .retry && v.detail.contains("5 minutes"),
               "a sign-in with no answer in 5 minutes wasn't stopped and said (\"\(v.title)\", \(stops) stops)")
        // Trying again starts a new one; the given-up sign-in's answer, arriving late, isn't taken for it.
        let stale = answer
        signInAgain()
        stale?(.success)
        expect(launches == 3 && { if case .waiting = signInRunner.run { return true } else { return false } }(),
               "a late answer from a sign-in that was given up was taken for the next one (\(signInRunner.run))")
        // The command failing says what Claude Code said (never an address).
        answer?(.failed(Probe.signInFailure("Login failed: state mismatch", status: 1)))
        expect(snapshot.signIn.detail.contains("Claude Code said: state mismatch.")
               && !Probe.signInFailure("see https://example.com/oauth?code=x", status: 1).contains("http")
               && !Probe.signInFailure("Login failed: key made-up-0123456789-abcdefghij-0123456789 refused", status: 1).contains("made-up")
               && Credentials.parse(#"{"claudeAiOauth":{"accessToken":"","loginEnded":"made-up 0123456789 with spaces"}}"#).status?.ended == "other",
               "a failed sign-in reads \"\(snapshot.signIn.detail)\"")
        // It works: the keychain record is new (signed in, a fresh end), so the probe's old "signed out" goes,
        // the notice says signed in and until when, and the signed-out alert is armed for next time.
        store.state.probeError = "Claude Code is signed out; run claude /login"
        store.state.probeRetryAt = now.addingTimeInterval(240)
        recompute()
        expect(Probe.isSignedOut(store.state.probeError ?? "") && store.state.signedOutTold != nil, "the signed-out state wasn't set up")
        signInAgain()
        answer?(.success)
        takeSignIn(signedIn(27.4 * day), at: now)
        v = snapshot.signIn
        expect(store.state.probeError == nil && store.state.probeRetryAt == nil && store.state.signedOutTold == nil,
               "after a new sign-in the probe's \"signed out\" or the sent alert was kept")
        expect(v.phase == .fine && v.visible && v.action == .none && v.title == "Signed in, ends \(SignInView.short(now.addingTimeInterval(27.4 * day)))"
               && snapshot.weekly?.blind != true,
               "after a new sign-in the notice reads \"\(v.title)\" (\(v.phase))")
        // Two minutes on the notice goes.
        signInRunner.tick(now: now.addingTimeInterval(SignInRunner.doneFor + 1))
        expect(!snapshot.signIn.visible, "the signed-in notice stayed up")
        // A later end date on a sign-in that never lapsed (signed in again early) is a new sign-in too.
        store.state.probeError = "Claude Code is signed out; run claude /login"
        takeSignIn(signedIn(28 * day), at: now)
        expect(store.state.probeError == nil, "an early new sign-in (a later end date) wasn't taken as one")
    }

    /// 1.5, the second pass (what Vinnie said yes to on Dec 17). Signed out, the week's card shows no reading once
    /// its last one is a day old, even with next to nothing spent here since (it still counted as exact); so does
    /// the Fable card, and the menu bar's % gets a "~" (the third pass, on his "Implement all changes and
    /// recommendations"). A failed probe is said in plain words in the footer and in the stalled-readings alert
    /// while the probe's own text stays what is saved and matched. With
    /// no 5-hour limit Sync may always probe; the meter's own probes still wait for use. The 7-day pace's tail and
    /// History's window peaks count the cloud sessions, as the caps they are divided by do. And the clocks'
    /// formatters are made again once macOS says the locale changed.
    private func secondPassChecks(mark: Date, turn: (Date, Int) -> Turn,
                                  setUp: (Date, [Turn], ExactReading?, Double?, Double?) -> Void,
                                  expect: (Bool, String) -> Void) {
        func near(_ a: Double?, _ b: Double, within: Double = 0.01) -> Bool { a.map { abs($0 - b) < within } ?? false }
        let now = mark.addingTimeInterval(20 * 86400)
        let day = 86400.0
        func week(_ pct: Double, read ago: TimeInterval, resetsIn: TimeInterval = 3 * 86400) -> ExactReading {
            ExactReading(at: now.addingTimeInterval(-ago), source: "probe",
                         weekly: Window(pct: pct, resetsAt: now.addingTimeInterval(resetsIn), at: now.addingTimeInterval(-ago)))
        }
        func cloud(_ cost: Double, from: Date, at: Date) -> CloudSpend {
            CloudSpend(at: at, from: from, seen: at, session: "synthetic-second", title: "Second pass", cost: cost, model: nil)
        }
        defer { historyOverride = nil }
        cloudSpend = []
        cloudKnown = false
        cloudReadAt = nil

        // Signed in, a reading two days old with $0.15 spent here since (0.15 points of a $100 cap) is shown as it
        // is: still exact. Signed out, the same card shows no reading: the meter can't know what the week has
        // moved by elsewhere. 1.4 blanked it only once enough was spent here to make it an estimate.
        setUp(now, [turn(now.addingTimeInterval(-3600), 10_000)], week(40, read: 2 * day), nil, 100)
        recompute()
        expect(snapshot.weekly?.exact == true && snapshot.weekly?.blind != true,
               "signed in, a two-day-old weekly reading with $0.15 spent since isn't shown as exact")
        takeSignIn(.init(signedIn: false, ends: now.addingTimeInterval(-day), ended: "time_limit"), at: now)
        expect(snapshot.signIn.phase == .out && snapshot.weekly?.blind == true,
               "signed out, a two-day-old weekly reading with next to nothing spent here since still shows as a reading")
        // One from two hours ago still shows.
        setUp(now, [], week(40, read: 7200), nil, 100)
        takeSignIn(.init(signedIn: false, ends: now.addingTimeInterval(-day), ended: "time_limit"), at: now)
        expect(snapshot.signIn.phase == .out && snapshot.weekly?.blind != true && snapshot.weekly?.pct == 40,
               "signed out, a weekly reading two hours old was blanked")

        // The same week on a plan with no 5-hour limit, with a Fable limit read as long ago. Signed in, the title is
        // the reading as it is and the Fable card shows its own. Signed out, the title's % gets the "~" of a
        // number that isn't current (the card under it says there is no reading), and the Fable card blanks by
        // the weekly card's rule; a Fable reading two hours old still shows.
        let signedOut = Credentials.Status(signedIn: false, ends: now.addingTimeInterval(-day), ended: "time_limit")
        func fableRead(_ ago: TimeInterval) -> Window {
            Window(pct: 3, resetsAt: now.addingTimeInterval(3 * day), at: now.addingTimeInterval(-ago))
        }
        setUp(now, [turn(now.addingTimeInterval(-3600), 10_000)], week(40, read: 2 * day), nil, 100)
        store.state.fiveHourGoneSince = now.addingTimeInterval(-10 * day)
        store.state.fable = fableRead(2 * day)
        recompute()
        expect(noFiveHourLimit && snapshot.menuTitle == "40% · 3d0h" && snapshot.fable?.limit?.pct == 3 && snapshot.fable?.limit?.blind != true,
               "signed in, a two-day-old week reads \"\(snapshot.menuTitle)\" in the menu bar, or its Fable card is blank")
        takeSignIn(signedOut, at: now)
        let blindWeekTitle = snapshot.menuTitle
        expect(snapshot.weekly?.blind == true && blindWeekTitle == "~40% · 3d0h",
               "signed out with a two-day-old weekly reading, the menu bar reads \"\(snapshot.menuTitle)\", not \"~40% · 3d0h\"")
        expect(snapshot.fable?.limit?.blind == true && snapshot.fable?.limit?.pct == 3,
               "signed out, a Fable reading two days old still shows as a reading beside a weekly card with none")
        setUp(now, [], week(40, read: 2 * day), nil, 100)
        store.state.fiveHourGoneSince = now.addingTimeInterval(-10 * day)
        store.state.fable = fableRead(7200)
        takeSignIn(signedOut, at: now)
        expect(snapshot.signIn.phase == .out && snapshot.fable?.limit?.blind != true && snapshot.fable?.limit?.pct == 3,
               "signed out, a Fable reading two hours old was blanked")
        // With a 5-hour limit: a 5-hour reading 15 minutes old with nothing spent since (still exact) and a
        // two-day-old week. Signed out both cards are blank, so whichever of the two the title shows (the
        // "Weekly % in menu bar" setting, left as it is) has the "~", and VoiceOver says "about".
        let both = ExactReading(at: now.addingTimeInterval(-900), source: "probe",
                                fiveHour: Window(pct: 40, resetsAt: now.addingTimeInterval(7200), at: now.addingTimeInterval(-900)),
                                weekly: Window(pct: 20, resetsAt: now.addingTimeInterval(3 * day), at: now.addingTimeInterval(-2 * day)))
        setUp(now, [], both, 30, 100)
        takeSignIn(signedOut, at: now)
        let blindTitle = snapshot.menuTitle
        expect(snapshot.fiveHour?.blind == true && snapshot.weekly?.blind == true
               && (showWeeklyInTitle ? blindTitle.hasSuffix(" wk ~20%") : blindTitle.hasPrefix("~40%"))
               && MenuBar.spoken(snapshot).contains("about 40%"),
               "signed out with both cards blank, the menu bar reads \"\(blindTitle)\" (\(MenuBar.spoken(snapshot))) as if exact")
        // The two titles the meter just made, and every shape a title takes with the "~" at its widest (typed out
        // here, put through the same `fittingTitle` the meter uses), inside the 140 pt beside the notch. The clock
        // is the real formatter's (its space before AM is a narrow one).
        let wideClock = Fmt.periodClock(Date(timeIntervalSince1970: 1_000_000_000 + 10 * 3600 + 49 * 60))
        let wideDay = Fmt.periodDayClock(Date(timeIntervalSince1970: 1_000_000_000 + 10 * 3600 + 49 * 60))
        let shapes = [blindWeekTitle, blindTitle, "~100% · 6d23h", "~100% · 4h59m", "~100%",
                      Fmt.fittingTitle(["~99% · cap \(wideDay)", "~99% · \(wideDay)"]),
                      Fmt.fittingTitle(["~99% · cap \(wideClock)", "~99% · \(wideClock)"]),
                      Fmt.fittingTitle(["~99% · cap \(wideClock)", "~99% · \(wideClock)", "~99%"]),
                      Fmt.fittingTitle(["cap \(wideClock) wk ~100%", "\(wideClock) wk ~100%", "~99% wk ~100%"]),
                      Fmt.fittingTitle(["4h59m wk ~100%", "~100% wk ~100%"]), "~100% wk ~100%"]
        let tooWide = shapes.filter { Fmt.titleWidth($0) > Fmt.titleTextBudget }
        expect(tooWide.isEmpty, "a menu bar title with the \"~\" is wider than \(Int(Fmt.titleTextBudget)) pt: \(tooWide.joined(separator: ", "))")

        // A failed probe. The words saved in state.json (and matched by `needsYou`) are the probe's own, spelled
        // out here so a rewording of them fails; the footer says it plainly, with when the next try is under it.
        setUp(now, [], week(40, read: 60), nil, 100)
        store.state.probeError = "Claude Code CLI not found"
        store.state.probeRetryAt = now.addingTimeInterval(300)
        recompute()
        expect(Probe.notFound == "Claude Code CLI not found" && Probe.needsYou(Probe.notFound) && !Probe.isSignedOut(Probe.notFound),
               "the probe's own words for a missing Claude Code changed, or stopped counting as one only you can fix")
        var said = snapshot.probeStatus ?? ""
        expect(said.hasPrefix("Claude Code wasn't found on this Mac. Install it, then press Sync.\nTries again at ")
               && !said.contains("CLI") && !said.contains("Probe failed") && store.state.probeError == "Claude Code CLI not found",
               "with Claude Code missing the footer reads \"\(said)\", or the saved text changed")
        expect(snapshot.probeBlocked == "Claude Code wasn't found, so none can be taken.",
               "with Claude Code missing, the card waiting for a reading still says one comes with the next message")
        // "Install it, then press Sync": with a 5-hour limit and no window open Sync runs only the usage report,
        // and that answering (Claude Code is there now) has to clear the line. An offline error is not its to clear.
        usageAnswered()
        recompute()
        expect(store.state.probeError == nil && snapshot.probeStatus == nil && snapshot.probeBlocked == nil,
               "the usage report answered, and the footer still says Claude Code wasn't found")
        store.state.probeError = Probe.noAnswer
        store.state.probeRetryAt = now.addingTimeInterval(300)
        usageAnswered()
        expect(store.state.probeError == Probe.noAnswer, "the usage report answering cleared a probe that got no answer")
        // One the next try may get past blocks nothing; one in Claude Code's own words is passed on as said.
        recompute()
        said = snapshot.probeStatus ?? ""
        expect(snapshot.probeBlocked == nil && said.hasPrefix("Claude Code didn't answer within a minute. This Mac may be offline.\n"),
               "a probe that got no answer reads \"\(said)\"")
        store.state.probeError = "API Error: 529 overloaded"
        store.state.probeRetryAt = now.addingTimeInterval(-60)
        recompute()
        expect(snapshot.probeStatus == "No exact reading. Claude Code said: API Error: 529 overloaded\nTries again with your next message.",
               "a probe failure in Claude Code's own words reads \"\(snapshot.probeStatus ?? "")\"")
        // The stalled-readings alert says the failure the way the footer does, not in the probe's own text. Where
        // those words already say what to do, "Try Sync" isn't added; with no failure it reads as it always did.
        let since = now.addingTimeInterval(-2 * 3600)
        let none = "None since \(Fmt.when(since)), so it's estimating."
        let trySync = "Try Sync; if that fails too, a Claude Code update may have changed what it reads."
        var alert = Notifier.stalledBody(since: since, probeError: Probe.notFound)
        expect(alert == "\(none) Claude Code wasn't found on this Mac. Install it, then press Sync."
               && !alert.contains("CLI") && !alert.contains("The probe says"),
               "with Claude Code missing the stalled-readings alert reads \"\(alert)\"")
        alert = Notifier.stalledBody(since: since, probeError: "API Error: 529 overloaded")
        expect(alert == "\(none) Claude Code said: API Error: 529 overloaded. \(trySync)"
               && Notifier.stalledBody(since: since, probeError: "API Error: 529 overloaded.\r") == alert,
               "the stalled-readings alert for a failure in Claude Code's own words reads \"\(alert)\"")
        expect(Notifier.stalledBody(since: since, probeError: Probe.noAnswer)
                   == "\(none) Claude Code didn't answer within a minute. This Mac may be offline. \(trySync)"
               && Notifier.stalledBody(since: since, probeError: nil) == "\(none) \(trySync)",
               "the stalled-readings alert with no answer, or with no failure, changed its words")

        // No 5-hour limit, nothing used here or in the cloud for six hours: the meter's own probes wait (there is
        // nothing new to measure), but Sync takes a reading, since a probe opens no window on such a plan. With a
        // 5-hour limit and no window open, not even Sync: it would open one.
        setUp(now, [turn(now.addingTimeInterval(-6 * 3600), 10_000)], week(40, read: 6 * 3600), nil, 100)
        store.state.fiveHourGoneSince = now.addingTimeInterval(-day)
        expect(noFiveHourLimit && !windowOpen(now) && !mayProbe(now, forced: false),
               "with no 5-hour limit and nothing used for six hours, the meter's own probes would run")
        expect(mayProbe(now, forced: true), "with no 5-hour limit, Sync takes no reading unless something was used in the last 10 minutes")
        store.state.fiveHourGoneSince = nil
        expect(!mayProbe(now, forced: true) && !mayProbe(now, forced: false),
               "with a 5-hour limit and no window open, a probe would run and open one")

        // The 7-day pace. Last week's final reading was 40%, four days ago, two days before its reset; $20 of cloud
        // work followed in that week (20 points of a $100 cap) and nothing on this Mac. This week reads 10%. Used in
        // four days: those 20 points and this week's 10, so 7.5 a day. From this Mac's logs alone it was 2.5.
        historyOverride = [ExactReading(at: now.addingTimeInterval(-4 * day), source: "probe",
                                        weekly: Window(pct: 40, resetsAt: now.addingTimeInterval(-2 * day), at: now.addingTimeInterval(-4 * day))),
                           week(10, read: 3600, resetsIn: 5 * day)]
        setUp(now, [], week(10, read: 3600, resetsIn: 5 * day), nil, 100)
        cloudSpend = [cloud(20, from: now.addingTimeInterval(-3 * day), at: now.addingTimeInterval(-2.5 * day))]
        cloudKnown = true
        recompute()
        expect(near(snapshot.weekly?.averagePerDay, 7.5),
               "the 7-day pace is \(snapshot.weekly?.averagePerDay ?? -1)% a day, not 7.5: the cloud work at the end of last week isn't in it")

        // History's 5-hour windows ($30 cap). A window opened three hours ago by $1.50 here, with $13.50 of cloud
        // work inside it and no reading: it peaks at 50%, not this Mac's 5%.
        let opened = Date(timeIntervalSince1970: (now.timeIntervalSince1970 / 600).rounded(.down) * 600).addingTimeInterval(-3 * 3600)
        let later = opened.addingTimeInterval(3 * 3600)
        historyOverride = []
        setUp(later, [turn(opened, 100_000)], nil, 30, nil)
        cloudSpend = [cloud(13.5, from: opened.addingTimeInterval(600), at: opened.addingTimeInterval(1800))]
        var windows = history().windows
        expect(windows.count == 1 && near(windows.first?.peak, 50) && windows.first?.exact == false,
               "a 5-hour window with $13.50 of cloud work in it peaks at \(windows.first?.peak ?? -1)% in History, not 50%")
        // The same window read at 20% an hour in ($15 behind it, so $0.75 a point), then $7.50 more in the cloud:
        // 30%. From this Mac's $1.50 alone the reading's own rate was $0.075 a point, and nothing came after it.
        historyOverride = [ExactReading(at: opened.addingTimeInterval(3600), source: "probe",
                                        fiveHour: Window(pct: 20, resetsAt: opened.addingTimeInterval(5 * 3600), at: opened.addingTimeInterval(3600)))]
        cloudSpend.append(cloud(7.5, from: opened.addingTimeInterval(2 * 3600), at: opened.addingTimeInterval(2.5 * 3600)))
        windows = history().windows
        expect(windows.count == 1 && near(windows.first?.peak, 30) && windows.first?.exact == true,
               "a 5-hour window read at 20%, then $7.50 of cloud work, peaks at \(windows.first?.peak ?? -1)% in History, not 30%")
        historyOverride = nil
        cloudSpend = []
        cloudKnown = false

        // The clocks. A formatter keeps the pattern it was made with, so after macOS says the locale changed (the
        // region, the 12/24-hour clock) each is made again at its next use: one more made, the same words here.
        let before = Fmt.when(now)
        let builds = Fmt.formatterBuilds
        NotificationCenter.default.post(name: NSLocale.currentLocaleDidChangeNotification, object: nil)
        let after = Fmt.when(now)
        expect(after == before && Fmt.formatterBuilds == builds + 1,
               "after a locale change the clocks' formatters weren't made again (\(Fmt.formatterBuilds - builds) made)")
    }

    /// The history log saves each reading as the meter held it, windows carried over from earlier
    /// readings included (a probe can leave one out: past the 5-hour cap it stopped reporting the
    /// weekly). Replayed as they are, those would count as new measurements of a stale number.
    private static func measuredOnly(_ r: ExactReading) -> ExactReading {
        var r = r
        let own = Meter.measured(by: r)
        if !own.contains("5h") { r.fiveHour = nil }
        if !own.contains("week") { r.weekly = nil }
        let at = r.at
        r.extras = r.extras.filter { abs(($0.value.at ?? at).timeIntervalSince(at)) < 1 }
        return r
    }
}
