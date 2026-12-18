import Foundation

/// Made-up states for `--render --fixture <name>`, so every look of the dropdown and History can
/// be checked without waiting for it to happen. Times are relative to now. Nothing here is read
/// by the running app.
@MainActor
enum Fixtures {
    static let popover = ["calm", "warn", "critical", "idle", "signedout", "empty", "loading", "trouble", "week", "long", "nofable", "samename",
                                 "ultra", "cloudtoday", "credits", "creditslow", "creditstyped", "creditsexpired", "creditsalert", "nocredits",
                                 "signinsoon", "signinanyday", "signinwaiting", "signinfailed", "signindone", "cloudburn", "cloudgap",
                                 "notices", "setaside", "signedoutweek"]
    static let history = ["fits", "thismac", "cloudonly", "uncalibrated", "ultra", "signedout", "young"]

    /// `weekScope` is the Today / This week picker; `tab` the dropdown's tab; `notice`, `hotkeyNotice` and
    /// `loginError` stand in for the meter's own footer lines. Main-actor, as the dropdown's tab names are.
    @MainActor
    struct Popover {
        var snapshot: Snapshot
        var weekScope = false
        var tab = DropdownTabs.usage
        var notice: String?
        var hotkeyNotice: String?
        var loginError: String?
    }

    static func popover(_ name: String) -> Popover? {
        switch name {
        case "calm": calm
        case "ultra": ultra
        case "cloudtoday": cloudtoday
        case "warn": warn
        case "critical": critical
        case "idle": idle
        case "signedout": signedout
        case "empty": empty
        case "loading": Popover(snapshot: Snapshot())
        case "trouble": trouble
        case "week": week
        case "long": long
        case "nofable": nofable
        case "samename": samename
        case "credits": credits(.init(left: 137.27, granted: 146.88, expires: now.addingTimeInterval(18 * 86400),
                                      setAt: now.addingTimeInterval(-86400), live: true, readAt: now.addingTimeInterval(-180),
                                      spent: 2.04, perDay: 1.62))
        case "creditslow": credits(.init(left: 31.40, granted: 146.88, expires: now.addingTimeInterval(18 * 86400),
                                         setAt: now.addingTimeInterval(-9 * 86400), live: true, readAt: now.addingTimeInterval(-180),
                                         spent: 105.87, perDay: 6.9))
        case "creditstyped": credits(.init(left: 137.27, granted: 146.88, expires: now.addingTimeInterval(18 * 86400),
                                           setAt: now.addingTimeInterval(-26 * 3600)))
        case "creditsexpired": credits(.init(left: 12.10, granted: 146.88, expires: now.addingTimeInterval(-2 * 86400),
                                             setAt: now.addingTimeInterval(-20 * 86400), expired: true))
        // The Usage tab with credits running out ("Credits · out …" in red) and extra usage off at its limit.
        case "creditsalert": usageTab(popover("creditslow"))
        // The Credits tab before a balance is typed in.
        case "nocredits": { var p = calm; p.tab = DropdownTabs.credits; return p }()
        // 1.4, Claude Code's sign-in: ending soon and any day now (gray, with the button), a sign-in from the
        // button under way, one that didn't finish, and one just made.
        case "signinsoon": signIn(ultra, phase: .soon, ends: now.addingTimeInterval(5.4 * 86400))
        case "signinanyday": signIn(ultra, phase: .anyDay, ends: now.addingTimeInterval(1.6 * 86400))
        case "signinwaiting": signIn(signedout, run: .waiting(since: now.addingTimeInterval(-40)))
        case "signinfailed": signIn(signedout, run: .failed(reason: "The browser didn't answer within 5 minutes.", at: now))
        case "signindone": signIn(ultra, phase: .fine, ends: now.addingTimeInterval(27.4 * 86400), run: .done(at: now))
        case "cloudburn": cloudburn
        case "cloudgap": cloudgap
        case "notices": notices
        case "setaside": setaside
        case "signedoutweek": signedoutweek
        default: nil
        }
    }

    /// 1.5: every other line the footer can say at once, in the meter's own words: an exact reading failing
    /// (offline), Open at login waiting for an OK (red), notifications blocked, and the shortcut taken.
    private static var notices: Popover {
        var p = idle
        p.snapshot.probeStatus = Meter.probeStatus(Probe.noAnswer, retryAt: now.addingTimeInterval(4 * 60), now: now)
        p.notice = Meter.blockedNotice
        p.hotkeyNotice = HotKey.takenNotice
        p.loginError = Meter.loginApprovalNotice
        return p
    }

    /// 1.5: launched with saved files that wouldn't read: state.json went back to its copy from this morning,
    /// and cloud.json was set aside (both kept, not deleted). On Ultra, as Vinnie's meter is.
    private static var setaside: Popover {
        var p = ultra
        p.notice = Meter.damagedNotice([StateStore.backupNotice(now.addingTimeInterval(-9 * 3600)), CloudSessions.damagedNotice])
        return p
    }

    /// 1.5: signed out since yesterday on Ultra, the week last read two days ago, and next to nothing spent on
    /// this Mac since. The weekly card shows no reading: with so little logged, 1.4 still called the two-day-old
    /// 40% exact and showed it. The Fable card, read as long ago, shows none either, and the menu bar's % gets
    /// the "~" of a number that isn't current. The header's ring still carries the old % (left as it was).
    private static var signedoutweek: Popover {
        var p = signedout
        p.snapshot.noFiveHourLimit = true
        p.snapshot.fiveHour = nil
        p.snapshot.signIn.since = now.addingTimeInterval(-26 * 3600)
        p.snapshot.cloudGap = now.addingTimeInterval(-26 * 3600)
        var w = weekly(40, left: 3 * 86400, exact: true, landing: 62, projection: "7-day pace: ~62% at reset",
                       budget: "Budget ~20%/day to the reset · 7-day average 7.3%/day")
        w.asOf = now.addingTimeInterval(-2 * 86400)
        w.blind = true
        p.snapshot.weekly = w
        p.snapshot.menuTitle = "~40% · 3d0h"
        p.snapshot.menuPct = 40
        p.snapshot.fable?.limit?.asOf = now.addingTimeInterval(-2 * 86400)
        p.snapshot.fable?.limit?.blind = true
        p.snapshot.todayCost = 0.12
        p.snapshot.todayTokens = 240_000
        p.snapshot.projects = [Row(id: "Claude Meter", cost: 0.12, tokens: 0)]
        p.snapshot.models = [Row(id: "Haiku 5.5", cost: 0.12, tokens: 0)]
        p.snapshot.daily = days([40, 0, 12, 66, 18, 0.4, 0.12])
        return p
    }

    /// The sign-in notice a History fixture is drawn with, if any.
    static func historySignIn(_ name: String) -> SignInView? {
        name == "signedout" ? signedout.snapshot.signIn : nil
    }

    private static func signIn(_ p: Popover, phase: SignInView.Phase? = nil, ends: Date? = nil, run: SignInRun = .idle) -> Popover {
        var p = p
        if let phase { p.snapshot.signIn.phase = phase }
        p.snapshot.signIn.ends = ends
        p.snapshot.signIn.run = run
        return p
    }

    /// 1.4: two project threads spending in the cloud beside one session on this Mac. Each cloud row says
    /// "Cloud session" under its name; the total and "3 working" count all three.
    private static var cloudburn: Popover {
        var p = cloudtoday
        p.snapshot.burning = [
            Burn(id: "cloud:1", name: "Fable sweep of Shift Hours", model: "Fable 5.2", perHour: 18.4, pctPerHour: 0.66, cloud: true),
            Burn(id: "a", name: "Claude Meter", model: "Sonnet 5.5", perHour: 4.12, pctPerHour: 0.15),
            Burn(id: "cloud:2", name: "Project coordinator (\"Workshop\")", model: "Opus 5.5", perHour: 2.3, pctPerHour: 0.08, cloud: true),
        ]
        return p
    }

    /// 1.4: signed in, but the sessions list hasn't answered for three hours (offline, an error). A gray line
    /// says so on top, Today's total says "cloud not read", and the Fable line still has cloud dollars in it.
    private static var cloudgap: Popover {
        var p = cloudtoday
        p.snapshot.cloudGap = now.addingTimeInterval(-3 * 3600)
        p.snapshot.fable?.cloudGap = true
        return p
    }

    static func history(_ name: String) -> History? {
        switch name {
        case "fits": fits
        case "thismac": thismac
        case "cloudonly": cloudonly
        case "uncalibrated": uncalibrated
        case "ultra": ultraHistory
        // 1.4: History while signed out, the red notice and its button on top (`historySignIn`).
        case "signedout": ultraHistory
        case "young": young
        default: nil
        }
    }

    // MARK: - Building blocks

    private static var now: Date { Date() }

    /// A bursty climb from 0 to `to`, over `from`...now.
    private static func climb(from start: Date, to pct: Double, until end: Date = Date()) -> [PacePoint] {
        let steps: [Double] = [0, 3, 2, 8, 6, 1, 0, 4, 9, 5, 2, 7, 10, 3, 6, 4]
        let total = steps.reduce(0, +)
        var used = 0.0
        return steps.enumerated().map { i, step in
            used += step
            let at = start.addingTimeInterval(end.timeIntervalSince(start) * Double(i) / Double(steps.count - 1))
            return PacePoint(at: at, pct: used / total * pct)
        }
    }

    private static func fiveHour(_ pct: Double, left: TimeInterval, exact: Bool = false, landing: Double? = nil,
                                 capIn: TimeInterval? = nil) -> WindowView {
        let resets = now.addingTimeInterval(left)
        let start = resets.addingTimeInterval(-5 * 3600)
        var w = WindowView(title: "5-hour window", pct: pct, resetsAt: resets, exact: exact,
                           asOf: now.addingTimeInterval(exact ? -120 : -180))
        w.start = start
        w.series = climb(from: start, to: pct)
        if !exact {
            w.accuracy = "±1.0"
            w.accuracyDetail = "Estimates have been within ±1.0 pts over 20 checks."
        }
        if let capIn {
            let capAt = now.addingTimeInterval(capIn)
            w.capAt = capAt
            w.projection = "At this pace: capped at \(Fmt.when(capAt))"
            w.projectionWarn = true
            w.pace = [PacePoint(at: now, pct: pct), PacePoint(at: capAt, pct: 100)]
        } else if let landing {
            w.atReset = landing
            w.projection = "At this pace: ~\(Fmt.pct(landing)) by reset"
            w.pace = [PacePoint(at: now, pct: pct), PacePoint(at: resets, pct: landing)]
        }
        return w
    }

    private static func weekly(_ pct: Double, left: TimeInterval, exact: Bool = false, landing: Double,
                               projection: String, projectionWarn: Bool = false, budget: String,
                               budgetWarn: Bool = false) -> WindowView {
        var w = WindowView(title: "Weekly · all models", pct: pct, resetsAt: now.addingTimeInterval(left),
                           exact: exact, asOf: now.addingTimeInterval(exact ? -120 : -180))
        if !exact {
            w.accuracy = "±0.3"
            w.accuracyDetail = "Estimates have been within ±0.3 pts over 20 checks."
        }
        w.averageAtReset = landing
        w.projection = projection
        w.projectionWarn = projectionWarn
        w.budget = budget
        w.budgetWarn = budgetWarn
        return w
    }

    /// The Fable limit as the usage report gave it: exact, read 4 minutes ago.
    private static func fable(_ pct: Double, left: TimeInterval) -> WindowView {
        WindowView(title: Meter.fableTitle, pct: pct, resetsAt: now.addingTimeInterval(left), exact: true,
                   asOf: now.addingTimeInterval(-240))
    }

    private static func days(_ costs: [Double]) -> [DayBar] {
        let today = Calendar.current.startOfDay(for: now)
        return costs.enumerated().map { i, cost in
            DayBar(day: Calendar.current.date(byAdding: .day, value: i - (costs.count - 1), to: today)!, cost: cost)
        }
    }

    /// A week that resets `left` from now: this Mac's spend on each local day so far (in order, the
    /// last one today), as `Meter.weekValue` lays the days out, and the cloud sessions' the same way
    /// (nil: the list never read). Counted from `restartedAgo` if set.
    private static func value(left: TimeInterval, perDay: [Double], cloudPerDay: [Double]? = nil, elsewhere: Double?,
                              restartedAgo: TimeInterval? = nil, models: [(String, Double)]) -> WeekValue {
        let resets = now.addingTimeInterval(left)
        let begin = restartedAgo.map { now.addingTimeInterval(-$0) } ?? resets.addingTimeInterval(-7 * 86400)
        let cal = Calendar.current
        var days: [ValueDay] = []
        var day = cal.startOfDay(for: resets.addingTimeInterval(-7 * 86400))
        let today = cal.startOfDay(for: now)
        let back = cal.dateComponents([.day], from: day, to: today).day ?? 0
        var i = 0
        while day < resets, let next = cal.date(byAdding: .day, value: 1, to: day) {
            let before = next <= begin
            let counts = day <= now && !before
            let spend = counts ? perDay[max(0, perDay.count - 1 - (back - i))] : 0
            var cloud = 0.0
            if counts, let c = cloudPerDay, !c.isEmpty { cloud = c[max(0, c.count - 1 - (back - i))] }
            days.append(ValueDay(day: day, mac: spend, cloud: cloud, future: day > now, before: before))
            day = next
            i += 1
        }
        var v = WeekValue(begin: begin, resets: resets, mac: days.reduce(0) { $0 + $1.mac },
                          cloud: cloudPerDay.map { _ in days.reduce(0) { $0 + $1.cloud } }, elsewhere: elsewhere)
        v.days = days
        v.models = models.map { Row(id: $0.0, cost: $0.1, tokens: 0) }
        v.modelsCloud = cloudPerDay != nil
        return v
    }

    private static func base(_ level: Level, title: String, pct: Double) -> Snapshot {
        var s = Snapshot()
        s.loaded = true
        s.calibrated = true
        s.hasReading = true
        s.tapSeen = now.addingTimeInterval(-240)
        s.menuTitle = title
        s.menuPct = pct
        s.level = level
        return s
    }

    // MARK: - Dropdown states

    /// A week spread over the apps: mostly Claude Code, some chat, Cowork and Claude Duet.
    private static var surfaces: [PlanCredits.Surface] {
        [.init(key: "claude_code", name: "Claude Code", pct: 86), .init(key: "chat", name: "Chats", pct: 8),
         .init(key: "cowork", name: "Cowork", pct: 4), .init(key: "claude_duet", name: "Claude Duet", pct: 2),
         .init(key: "other", name: "Other", pct: 0)]
    }

    /// The calm dropdown with the API credits card; running low, the `long` stress case with it, since the
    /// card adds height to the tallest dropdown.
    private static func credits(_ c: CreditsView) -> Popover {
        let low = c.runsOut.map { out in c.lapses.map { out < $0 } ?? false } ?? false
        var p = low ? long : calm
        p.snapshot.credits = c
        // claude.ai usage credits beside it: under the limit, or (running low) the limit reached.
        p.snapshot.planCredits = PlanCredits.Reading(at: now.addingTimeInterval(-120), balance: 0, everOn: true,
                                                     extraOn: !low, usedThisMonth: low ? 42.08 : 12.40, monthlyLimit: 40,
                                                     limitReached: low)
        p.tab = DropdownTabs.credits
        return p
    }

    private static func usageTab(_ p: Popover?) -> Popover? {
        p.map { var p = $0; p.tab = DropdownTabs.usage; return p }
    }

    private static var calm: Popover {
        var s = base(.normal, title: "34% · 2h50m", pct: 34)
        s.fiveHour = fiveHour(34, left: 2.83 * 3600, exact: true, landing: 48)
        s.weekly = weekly(41, left: 3.2 * 86400, landing: 78, projection: "7-day pace: ~78% at reset · today's: ~70%",
                          budget: "Budget ~18%/day to the reset · 7-day average 11%/day")
        s.weekSurfaces = surfaces
        s.fable = FableView(limit: fable(7, left: 3.2 * 86400), fiveHourCost: 1.1, fiveHourPts: 2.8,
                            weekCost: 6.2, weekTokens: 2_300_000, weekPts: 0.9, todayCost: 2.2)
        s.burning = [Burn(id: "a", name: "Claude Meter", model: "Fable 5.1", perHour: 4.12, pctPerHour: 2.5)]
        s.todayCost = 21.4
        s.todayTokens = 48_000_000
        s.cacheHit = 0.96
        s.projects = [Row(id: "Claude Meter", cost: 14.2, tokens: 0), Row(id: "Pocket Saloon", cost: 6.9, tokens: 0),
                      Row(id: "Five Card Poker", cost: 0.3, tokens: 0)]
        s.models = [Row(id: "Opus 5.5", cost: 18.7, tokens: 0), Row(id: "Fable 5.1", cost: 2.2, tokens: 0),
                    Row(id: "Haiku 4.5", cost: 0.5, tokens: 0)]
        s.daily = days([88, 140, 52, 12, 0, 96, 21.4])
        s.weekValue = value(left: 3.2 * 86400, perDay: [38, 140, 52, 12, 0, 21.4], elsewhere: nil,
                            models: [("Opus 5.5", 240), ("Fable 5.1", 18)])
        return Popover(snapshot: s)
    }

    /// Calm on a verified Ultra account: no 5-hour limit, so the weekly card leads and the ring shows the week.
    private static var ultra: Popover {
        var p = calm
        p.snapshot.noFiveHourLimit = true
        p.snapshot.fiveHour = nil
        p.snapshot.menuPct = 41
        p.snapshot.menuTitle = "41% · 3d4h"
        p.snapshot.fable?.fiveHourCost = nil
        p.snapshot.burning = [Burn(id: "a", name: "Claude Meter", model: "Fable 5.1", perHour: 4.12, pctPerHour: 0.15)]
        return p
    }

    /// A day spent in project threads (1.3), on Ultra: little on this Mac, most of it cloud sessions. Today lists
    /// them with this Mac's projects and its total says both, the models and the day bars count both, and the Fable
    /// card's line says "This Mac + cloud".
    private static var cloudtoday: Popover {
        var p = ultra
        p.snapshot.burning = []
        p.snapshot.todayCost = 55.94
        p.snapshot.todayCloud = 52.84
        p.snapshot.todayTokens = 3_400_000
        p.snapshot.cacheHit = 0.94
        p.snapshot.projects = [
            Row(id: "Cloud: Fable sweep of Shift Hours", cost: 14.18, tokens: 0, cloud: true),
            Row(id: "Cloud: Spec wired-only arm control electronics", cost: 7.95, tokens: 0, cloud: true),
            Row(id: "Cloud: Project coordinator (\"Workshop\")", cost: 6.98, tokens: 0, cloud: true),
            Row(id: "Utilities", cost: 1.41, tokens: 0), Row(id: "shift-hours-site", cost: 1.05, tokens: 0),
            Row(id: "Code", cost: 0.64, tokens: 0),
        ]
        p.snapshot.models = [Row(id: "Sonnet 5.5", cost: 33.5, tokens: 0), Row(id: "Fable 5.2", cost: 19.3, tokens: 0),
                             Row(id: "Opus 5.5", cost: 3.1, tokens: 0)]
        p.snapshot.daily = days([12, 0, 110, 4, 0, 10.7, 55.94])
        p.snapshot.fable = FableView(limit: fable(5, left: 3.2 * 86400), weekCost: 29.93, weekTokens: 1_200_000, weekPts: 2.5,
                                     todayCost: 19.3, cloud: true, weekCloud: 27.47)
        return p
    }

    private static var warn: Popover {
        var s = base(.warn, title: "~78% · 1h10m", pct: 78)
        s.fiveHour = fiveHour(78, left: 70 * 60, landing: 96)
        s.weekly = weekly(73, left: 16.3 * 3600, landing: 80, projection: "7-day pace: ~80% at reset · today's: ~84%",
                          budget: "Budget ~40%/day to the reset · 7-day average 11%/day")
        s.fable = FableView(limit: fable(74, left: 16.3 * 3600), fiveHourCost: 0, fiveHourPts: 0,
                            weekCost: 212, weekTokens: 180_000_000, weekPts: 14, todayCost: 0)
        s.burning = [
            Burn(id: "a", name: "Pocket Saloon", model: "Opus 5.5", perHour: 8.71, pctPerHour: 5.3),
            Burn(id: "b", name: "Frontier Universe", model: "Opus 5.5", perHour: 6.54, pctPerHour: 4.0),
            Burn(id: "c", name: "Claude Meter", model: "Sonnet 5.5", perHour: 1.20, pctPerHour: 0.7),
            Burn(id: "h", name: "Shift Hours", model: "Fable 5.1", perHour: 0.90, pctPerHour: 0.5),
        ]
        s.cooling = [
            Cooling(id: "d", name: "Five Card Poker", coldAt: now.addingTimeInterval(6 * 60), extra: 1.00, extraPct: 0.6, model: "Fable 5.1"),
            Cooling(id: "e", name: "Pocket Saloon", coldAt: now.addingTimeInterval(39 * 60), extra: 5.75, extraPct: 3.5, model: "Opus 5.5"),
        ]
        s.todayCost = 139
        s.todayTokens = 396_000_000
        s.cacheHit = 0.98
        s.projects = [Row(id: "Pocket Saloon", cost: 125, tokens: 0), Row(id: "Claude Meter", cost: 8.85, tokens: 0),
                      Row(id: "Frontier Universe", cost: 4.66, tokens: 0), Row(id: "Five Card Poker", cost: 0.5, tokens: 0)]
        s.models = [Row(id: "Opus 5.5", cost: 138, tokens: 0), Row(id: "Sonnet 5.5", cost: 0.36, tokens: 0),
                    Row(id: "Haiku 4.5", cost: 0.07, tokens: 0)]
        s.daily = days([310, 28, 140, 22, 25, 72, 139])
        s.weekValue = value(left: 16.3 * 3600, perDay: [90, 310, 28, 140, 22, 25, 139],
                            cloudPerDay: [0, 12, 0, 38, 9, 0, 21], elsewhere: 29,
                            models: [("Opus 5.5", 690), ("Sonnet 5.5", 41)])
        return Popover(snapshot: s)
    }

    private static var critical: Popover {
        var s = base(.critical, title: "~94% · cap \(Fmt.periodClock(Date().addingTimeInterval(14 * 60)))", pct: 94)
        s.fiveHour = fiveHour(94, left: 55 * 60, capIn: 14 * 60)
        s.capWarning = now.addingTimeInterval(14 * 60)
        s.weekly = weekly(91, left: 1.6 * 86400, landing: 112,
                          projection: "7-day pace: out \(Fmt.when(Date().addingTimeInterval(20 * 3600))) · today's: out \(Fmt.when(Date().addingTimeInterval(6 * 3600)))",
                          projectionWarn: true,
                          budget: "Budget ~5.6%/day to the reset · 7-day average 13%/day", budgetWarn: true)
        s.extras = [
            WindowView(title: "Weekly · Opus", pct: 88, resetsAt: now.addingTimeInterval(1.6 * 86400), exact: false,
                       asOf: now.addingTimeInterval(-600)),
            WindowView(title: "Weekly · Sonnet", pct: 12, resetsAt: now.addingTimeInterval(1.6 * 86400), exact: false,
                       asOf: now.addingTimeInterval(-3 * 3600)),
        ]
        s.burning = [
            Burn(id: "a", name: "Frontier Universe", model: "Opus 5.5", perHour: 48.2, pctPerHour: 29),
            Burn(id: "b", name: "Pocket Saloon", model: "Opus 5.5", perHour: 9.1, pctPerHour: 5.5),
            Burn(id: "c", name: "Pocket Saloon", model: "Opus 5.5", perHour: 6.5, pctPerHour: 3.9),
            Burn(id: "f", name: "Claude Meter", model: "Fable 5.1", perHour: 3.2, pctPerHour: 1.9),
        ]
        s.fable = FableView(limit: fable(92, left: 1.6 * 86400), fiveHourCost: 6.2, fiveHourPts: 3.7,
                            weekCost: 318, weekTokens: 260_000_000, weekPts: 21, todayCost: 6.2)
        s.runaways = [Runaway(id: "a", name: "Frontier Universe", pct: 23)]
        s.cooling = [
            Cooling(id: "d", name: "Five Card Poker", coldAt: now.addingTimeInterval(4 * 60), extra: 1.00, extraPct: 0.6, model: "Haiku 4.5"),
            Cooling(id: "e", name: "Pocket Saloon", coldAt: now.addingTimeInterval(21 * 60), extra: 5.75, extraPct: 3.5, model: "Opus 5.5"),
            Cooling(id: "g", name: "Claude Meter", coldAt: now.addingTimeInterval(52 * 60), extra: 2.10, extraPct: 1.3, model: "Fable 5.1"),
        ]
        s.todayCost = 212
        s.todayTokens = 610_000_000
        s.cacheHit = 0.97
        s.projects = [Row(id: "Frontier Universe", cost: 120, tokens: 0), Row(id: "Pocket Saloon", cost: 80, tokens: 0),
                      Row(id: "Claude Meter", cost: 11, tokens: 0), Row(id: "Five Card Poker", cost: 1, tokens: 0)]
        s.models = [Row(id: "Opus 5.5", cost: 205, tokens: 0), Row(id: "Fable 5.1", cost: 6.2, tokens: 0),
                    Row(id: "Haiku 4.5", cost: 0.8, tokens: 0)]
        s.daily = days([180, 240, 160, 30, 90, 260, 212])
        s.weekValue = value(left: 1.6 * 86400, perDay: [60, 180, 240, 160, 30, 90, 212],
                            cloudPerDay: [0, 24, 51, 0, 0, 18, 7], elsewhere: 40,
                            models: [("Opus 5.5", 940), ("Fable 5.1", 32)])
        return Popover(snapshot: s)
    }

    private static var idle: Popover {
        var s = base(.normal, title: "~0%", pct: 0) // an estimated 0%: no window is open
        s.fiveHour = WindowView(title: "5-hour window", pct: 0, exact: false, asOf: now.addingTimeInterval(-6 * 3600),
                                idle: true)
        s.weekly = weekly(22, left: 5.1 * 86400, exact: true, landing: 51, projection: "7-day pace: ~51% at reset",
                          budget: "Budget ~15%/day to the reset · 7-day average 6.4%/day")
        s.fable = FableView(limit: fable(0, left: 5.1 * 86400), weekCost: 0, weekPts: 0)
        s.todayCost = 3.1
        s.todayTokens = 6_200_000
        s.cacheHit = 0.91
        s.projects = [Row(id: "Claude Meter", cost: 3.1, tokens: 0)]
        s.models = [Row(id: "Opus 5.5", cost: 3.1, tokens: 0)]
        s.daily = days([40, 0, 12, 66, 18, 0, 3.1])
        return Popover(snapshot: s)
    }

    /// Signed out since this morning: no probe answers, so both cards say so instead of an idle ~0%
    /// and a day-old weekly estimate.
    private static var signedout: Popover {
        var s = base(.normal, title: "~0%", pct: 0)
        // Nothing that needs the sign-in has spoken since it ended: no statusline, a Fable reading from before.
        s.tapSeen = nil
        // 1.4: the red notice on top, with since when and the button (the footer's "Probe failed" line no longer
        // repeats a sign-out); Today says the cloud isn't read.
        s.signIn.phase = .out
        s.signIn.since = now.addingTimeInterval(-4 * 3600)
        s.cloudGap = now.addingTimeInterval(-4 * 3600)
        var f = WindowView(title: "5-hour window", pct: 0, exact: false, asOf: now.addingTimeInterval(-4 * 3600), idle: true)
        f.blind = true
        s.fiveHour = f
        var w = weekly(18, left: 2.1 * 86400, landing: 40, projection: "7-day pace: ~40% at reset",
                       budget: "Budget ~39%/day to the reset · 7-day average 6.4%/day")
        w.asOf = now.addingTimeInterval(-30 * 3600)
        w.blind = true
        s.weekly = w
        s.fable = FableView(limit: fable(3, left: 2.1 * 86400), weekCost: 0, weekPts: 0)
        s.fable?.limit?.asOf = now.addingTimeInterval(-5 * 3600)
        s.todayCost = 3.1
        s.todayTokens = 6_200_000
        s.cacheHit = 0.91
        s.projects = [Row(id: "Claude Meter", cost: 3.1, tokens: 0)]
        s.models = [Row(id: "Opus 5.5", cost: 3.1, tokens: 0)]
        s.daily = days([40, 0, 12, 66, 18, 0, 3.1])
        return Popover(snapshot: s)
    }

    private static var empty: Popover {
        var s = Snapshot()
        s.loaded = true
        s.menuTitle = "$0.42 today"
        s.todayCost = 0.42
        s.todayTokens = 310_000
        s.projects = [Row(id: "Claude Meter", cost: 0.42, tokens: 0)]
        s.models = [Row(id: "Sonnet 5.5", cost: 0.42, tokens: 0)]
        s.daily = days([0, 0, 0, 0, 0, 0, 0.42])
        return Popover(snapshot: s)
    }

    /// Claude Code isn't on this Mac (or not where the meter looks), so no exact reading can be taken, and Sync was
    /// pressed with no 5-hour window open. A sign-out isn't said here: it has its own notice on top (`signedout`).
    private static var trouble: Popover {
        var s = base(.normal, title: "$17.80 today", pct: 0) // no 5-hour card, so the day's spend
        s.calibrated = false
        s.tapSeen = nil
        // As the meter says it (`Meter.probeStatus`), retried every 5 minutes as a failure only you can fix is; and
        // the card that waits for a reading says none can come (`Probe.blocked`), not "with your next message".
        s.probeStatus = Meter.probeStatus(Probe.notFound, retryAt: now.addingTimeInterval(5 * 60), now: now)
        s.probeBlocked = Probe.blocked(Probe.notFound)
        var w = weekly(55, left: 2.4 * 86400, landing: 84, projection: "7-day pace: ~84% at reset",
                       budget: "Budget ~19%/day to the reset · this week's average 12%/day")
        w.accuracy = nil
        w.accuracyDetail = nil
        w.asOf = now.addingTimeInterval(-5 * 3600)
        s.weekly = w
        s.todayCost = 17.8
        s.todayTokens = 41_000_000
        s.projects = [Row(id: "Pocket Saloon", cost: 17.8, tokens: 0)]
        s.models = [Row(id: "Opus 5.5", cost: 17.8, tokens: 0)]
        s.daily = days([60, 75, 30, 0, 44, 52, 17.8])
        return Popover(snapshot: s, notice: Meter.noWindowNotice)
    }

    private static var week: Popover {
        var p = warn
        p.snapshot.weekShares = [
            Share(id: "Pocket Saloon", pct: 41, cost: 610), Share(id: "Frontier Universe", pct: 14, cost: 205),
            Share(id: "Cloud: Nightly dependency sweep across every repo", pct: 5, cost: 74, cloud: true),
            Share(id: "Claude Meter", pct: 4, cost: 57), Share(id: "Five Card Poker", pct: 3, cost: 44),
        ]
        p.snapshot.weekElsewhere = 6
        p.weekScope = true
        return p
    }

    private static var long: Popover {
        var p = critical
        let name = "An extraordinarily long project name that keeps going"
        p.snapshot.burning = [
            // Its name is shared with a cold row, so both are tagged: here the longest tag there is.
            Burn(id: "a", name: name, model: "Sonnet 5.5", perHour: 1240, pctPerHour: 140, tag: "started 9:41 PM"),
            Burn(id: "b", name: "Another session with a very long custom title", model: "Opus 5.5", perHour: 312, pctPerHour: 38),
            // 1.4: a cloud session with a long title, "Cloud session" under it.
            Burn(id: "cloud:x", name: "A project thread whose title keeps going and going", model: "Fable 5.2", perHour: 96.4, pctPerHour: 11.2, cloud: true),
            Burn(id: "c", name: "Pocket Saloon", model: "Haiku 4.5", perHour: 0.04, pctPerHour: 0.02),
            Burn(id: "f", name: "Claude Meter", model: "claude-experimental-9", perHour: 12.5, pctPerHour: 7.6),
            Burn(id: "i", name: "Shift Hours", model: "Fable 5.1", perHour: 2.1, pctPerHour: 1.3),
            Burn(id: "j", name: "Surge", model: "Opus 5.5", perHour: 1.4, pctPerHour: 0.8),
            Burn(id: "k", name: "Parlay refresh", model: "Haiku 4.5", perHour: 0.6, pctPerHour: 0.4),
        ]
        p.snapshot.runaways = [Runaway(id: "a", name: name, pct: 64), Runaway(id: "b", name: "Another", pct: 21)]
        p.snapshot.cooling = [
            Cooling(id: "d", name: name, coldAt: now.addingTimeInterval(59 * 60), extra: 41.8, extraPct: 25, tag: "started 9:41 PM", model: "Sonnet 5.5"),
            Cooling(id: "e", name: "Short", coldAt: now.addingTimeInterval(60), extra: 0.01, extraPct: nil, model: "claude-experimental-9"),
        ]
        // 1.4: the sign-in notice at its widest: a failed sign-in's two buttons beside its longest sentence.
        p.snapshot.signIn.phase = .anyDay
        p.snapshot.signIn.ends = now.addingTimeInterval(1.2 * 86400)
        p.snapshot.signIn.run = .failed(reason: Probe.signInFailure("Login failed: " + String(repeating: "the sign-in server said no and kept talking ", count: 4), status: 1), at: now)
        // With cloud sessions (1.3): the widest Today total, a long cloud title, and the Fable line at its longest
        // ("Mac + cloud: …" beside a 5-hour part).
        p.snapshot.todayCost = 6_052
        p.snapshot.todayCloud = 1_240
        p.snapshot.todayTokens = 1_420_000_000
        p.snapshot.projects = [Row(id: name, cost: 4_100, tokens: 0),
                               Row(id: "Cloud: A project thread whose title keeps going and going", cost: 1_240, tokens: 0, cloud: true),
                               Row(id: "Pocket Saloon", cost: 690, tokens: 0),
                               Row(id: "x", cost: 22, tokens: 0), Row(id: "Claude Meter", cost: 0.004, tokens: 0)]
        p.snapshot.daily = days([1200, 4_812, 300, 0, 0, 2_200, 6_052])
        p.snapshot.fable = FableView(limit: fable(92, left: 1.6 * 86400), fiveHourCost: 46.2, fiveHourPts: 27.7,
                                     weekCost: 1_318, weekTokens: 260_000_000, weekPts: 87, todayCost: 46.2,
                                     cloud: true, weekCloud: 1_000)
        // The widest the weekly card's value line gets: "~$12.4k" and a three-digit multiple.
        p.snapshot.weekValue = value(left: 1.6 * 86400, perDay: [400, 1200, 4_812, 300, 0, 0, 4_812],
                                     cloudPerDay: [0, 140, 320, 0, 0, 96, 210], elsewhere: 110,
                                     models: [("Opus 5.5", 11_000)])
        return p
    }

    /// Several threads in one folder, all named alike, as the desktop app's Remote Control sessions
    /// are: tagged rows in both lists, so the names must still read.
    private static var samename: Popover {
        var p = calm
        let name = "Remote Control session"
        p.snapshot.burning = [
            Burn(id: "a", name: name, model: "Opus 5.5", perHour: 16.83, pctPerHour: 7.6, tag: "started Sun 9:32 PM"),
            Burn(id: "b", name: name, model: "Opus 5.5", perHour: 9.76, pctPerHour: 4.4, tag: "started 12:13 AM"),
            Burn(id: "c", name: "Claude Meter", model: "Fable 5.1", perHour: 4.12, pctPerHour: 2.5),
        ]
        p.snapshot.cooling = [
            Cooling(id: "d", name: name, coldAt: now.addingTimeInterval(20 * 60), extra: 2.51, extraPct: 1.4, tag: "started 11:02 AM", model: "Opus 5.5"),
            Cooling(id: "e", name: name, coldAt: now.addingTimeInterval(27 * 60), extra: 1.70, extraPct: 1.0, tag: "started 12:40 PM", model: "Sonnet 5.5"),
            // One whose start is past the logs' edge says when it last ran instead.
            Cooling(id: "f", name: name, coldAt: now.addingTimeInterval(32 * 60), extra: 2.24, extraPct: 1.3, tag: "27m", model: "Haiku 4.5"),
        ]
        return p
    }

    /// A plan with no separate Fable limit: the card says so over this Mac's Fable use.
    private static var nofable: Popover {
        var p = calm
        p.snapshot.fable = FableView(limit: nil, noLimit: true, fiveHourCost: 1.1, fiveHourPts: 2.8,
                                     weekCost: 6.2, weekTokens: 2_300_000, weekPts: 0.9, todayCost: 2.2)
        return p
    }

    // MARK: - History states

    private static func plans(current: Plan, _ rows: [(Plan, Int, Double?, Double?, Date?, Bool)]) -> [PlanFit] {
        rows.map { PlanFit(plan: $0.0, current: $0.0 == current, capped: $0.1, peak: $0.2, weekAtReset: $0.3,
                           weekRunsOut: $0.4, weekOver: $0.5, hasFiveHour: $0.0.fiveHourMultiplier != nil) }
    }

    private static var fits: History {
        var h = History()
        h.calibrated = true
        h.surfaces = surfaces
        let peaks: [Double] = [12, 31, 8, 44, 22, 5, 58, 19, 37, 9, 26, 41]
        h.windows = peaks.enumerated().map { i, peak in
            // The last one is still open: it began two hours ago.
            let start = i == peaks.count - 1 ? now.addingTimeInterval(-2 * 3600)
                : now.addingTimeInterval(-Double(peaks.count - i) * 13 * 3600)
            return HistoryWindow(start: start, end: start.addingTimeInterval(5 * 3600), peak: peak,
                                 exact: i % 3 != 1, open: i == peaks.count - 1)
        }
        h.weekStart = now.addingTimeInterval(-3.5 * 86400)
        h.weekEnd = h.weekStart!.addingTimeInterval(7 * 86400)
        h.weekSeries = climb(from: h.weekStart!, to: 35)
        h.weekNow = 35
        h.weekAtReset = 70
        h.weekRate = 0.42
        h.exactSince = now.addingTimeInterval(-6 * 86400)
        h.value = value(left: 3.5 * 86400, perDay: [38, 112, 96, 148, 146], cloudPerDay: [0, 14, 31, 0, 22], elsewhere: 42,
                        models: [("Opus 5.5", 402), ("Sonnet 5.5", 18.4), ("Fable 5.1", 7.9), ("Haiku 5.5", 2.6), ("Opus 5", 0.4)])
        h.plans = plans(current: .max5x, [
            (.pro, 4, 290, nil, now.addingTimeInterval(86400), false),
            (.max5x, 0, 58, 70, nil, false),
            (.max20x, 0, nil, 35, nil, false),
        ])
        return h
    }

    /// Ultra with no 5-hour limit: no windows chart, and Plan fit judges the week alone.
    private static var ultraHistory: History {
        var h = fits
        h.windows = []
        h.noFiveHourLimit = true
        h.plans = plans(current: .max20x, [
            (.pro, 0, nil, 350, now.addingTimeInterval(86400), false),
            (.max5x, 0, nil, 70, nil, false),
            (.max20x, 0, nil, 35, nil, false),
        ])
        return h
    }

    /// Nothing beyond this Mac's use (no "~", no elsewhere), in a week Anthropic reset early two
    /// days ago: the days before that count for nothing.
    private static var thismac: History {
        var h = fits
        h.value = value(left: 2.5 * 86400, perDay: [0, 0, 0, 22, 61, 8.4], elsewhere: nil, restartedAgo: 2 * 86400,
                        models: [("Sonnet 5.5", 61), ("Haiku 5.5", 30.4)])
        // The climb drops to 0 at the early reset and climbs again, as `Meter.history` draws it.
        let restart = now.addingTimeInterval(-2 * 86400)
        h.weekSeries = climb(from: h.weekStart!, to: 18, until: restart)
            + [PacePoint(at: restart.addingTimeInterval(1), pct: 0)]
            + climb(from: restart.addingTimeInterval(3600), to: 35).dropFirst()
        return h
    }

    /// A week six hours old (a reset at a time of day, so eight dates), with two windows capped (one exact at
    /// 100%, as a reading says it, one estimated past it) and one at 92%: the early-week look and the red bars.
    private static var young: History {
        var h = fits
        let peaks: [Double] = [31, 100, 22, 92, 108]
        h.windows = peaks.enumerated().map { i, peak in
            let start = now.addingTimeInterval(-Double(peaks.count - i) * 30 * 3600)
            return HistoryWindow(start: start, end: start.addingTimeInterval(5 * 3600), peak: peak, exact: i < 3, open: false)
        }
        h.weekStart = now.addingTimeInterval(-6 * 3600)
        h.weekEnd = h.weekStart!.addingTimeInterval(7 * 86400)
        h.weekSeries = climb(from: h.weekStart!, to: 5)
        h.weekNow = 5
        h.weekAtReset = 25
        h.weekRateIsAverage = true
        h.value = value(left: 7 * 86400 - 6 * 3600, perDay: [45.64], cloudPerDay: [30.67], elsewhere: nil,
                        models: [("Fable 5.2", 42.11), ("Opus 5.5", 19.02), ("Sonnet 5.5", 15.03), ("Haiku 5.5", 0.15)])
        h.plans = plans(current: .max5x, [
            (.pro, 3, 540, nil, now.addingTimeInterval(4 * 86400), false),
            (.max5x, 2, 108, 25, nil, false),
            (.max20x, 0, nil, 13, nil, false),
        ])
        return h
    }

    /// The cloud sessions account for everything beyond this Mac (no Other), so the total is exact: no "~".
    private static var cloudonly: History {
        var h = fits
        h.value = value(left: 3.5 * 86400, perDay: [38, 112, 96, 148, 146], cloudPerDay: [6, 41, 0, 58, 33], elsewhere: nil,
                        models: [("Opus 5.5", 402), ("Sonnet 5.5", 18.4), ("Fable 5.1", 7.9), ("Haiku 5.5", 2.6), ("Opus 5", 0.4)])
        return h
    }

    private static var uncalibrated: History {
        var h = History()
        h.plans = plans(current: .max5x, [
            (.pro, 0, 0, nil, nil, false), (.max5x, 0, 0, nil, nil, false), (.max20x, 0, nil, nil, nil, false),
        ])
        return h
    }
}
