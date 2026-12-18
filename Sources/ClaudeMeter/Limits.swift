import Foundation

/// A plan-limit window as Anthropic reports it.
struct Window: Codable {
    var pct: Double
    var resetsAt: Date
    /// When this window's % was measured. A reading can carry a window forward from an
    /// earlier one, so the reading's own time isn't always this window's.
    var at: Date?
    /// When Anthropic reset this window's usage before its reset time (it did on Oct 7: the weekly
    /// went from 87% to 0 with the same Wednesday reset), as near as the readings can tell: the last
    /// higher measurement. From then its % no longer counts from the window's start.
    var restartedAt: Date?
    /// The reset wasn't noticed until long after (nothing was measuring in between), so
    /// `restartedAt` is when it was seen, not when it happened, and the window can't teach a cap.
    var restartedLate: Bool?

    /// Sources disagree by seconds on the same reset (18:59:59.5 vs 19:00:00), and an estimated
    /// window by a few minutes, so two resets this close are the same window.
    static func same(_ a: Date?, _ b: Date?) -> Bool {
        guard let a, let b else { return a == nil && b == nil }
        return abs(a.timeIntervalSince(b)) < 900
    }

    /// The reset on the minute it means.
    var normalized: Window {
        Window(pct: pct, resetsAt: Date(timeIntervalSince1970: (resetsAt.timeIntervalSince1970 / 60).rounded() * 60),
               at: at, restartedAt: restartedAt, restartedLate: restartedLate)
    }
}

/// An exact reading of the plan limits, from whichever source had one.
struct ExactReading: Codable {
    var at: Date
    /// "probe" (a headless Claude Code turn), "tap" (Claude Code statusline), "app" (read from the desktop app)
    var source: String
    var fiveHour: Window?
    var weekly: Window?
    /// Per-model weekly buckets, keyed by label ("Weekly · Fable").
    var extras: [String: Window] = [:]
    /// Taken while the plan had no 5-hour limit (`Meter.noFiveHourLimit`), so the replay knows when it switched.
    var noFiveHourLimit: Bool?

    init(at: Date, source: String, fiveHour: Window? = nil, weekly: Window? = nil, extras: [String: Window] = [:]) {
        self.at = at
        self.source = source
        self.fiveHour = fiveHour
        self.weekly = weekly
        self.extras = extras
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        at = try c.decode(Date.self, forKey: .at)
        source = try c.decodeIfPresent(String.self, forKey: .source) ?? "unknown"
        fiveHour = try c.decodeIfPresent(Window.self, forKey: .fiveHour)
        weekly = try c.decodeIfPresent(Window.self, forKey: .weekly)
        extras = try c.decodeIfPresent([String: Window].self, forKey: .extras) ?? [:]
        noFiveHourLimit = try c.decodeIfPresent(Bool.self, forKey: .noFiveHourLimit)
    }
}

/// $-equivalent spend that equals 100% of a window, learned from exact readings.
struct Calibration: Codable {
    var cap5h: Double?
    var capWeek: Double?
    var updatedAt: Date?
    /// How turns were costed when each cap was learned (`Meter.costBasis`). A cap learned
    /// under older costing is replaced, not blended, by the next reading.
    var basis5h: Int?
    var basisWeek: Int?
}

/// What the meter was showing when an exact reading arrived.
struct Check: Codable {
    var at: Date
    /// "5h" or "week"
    var window: String
    var estimated: Double
    var exact: Double
    var minutesSinceExact: Double
    /// The reading the estimate was made from (a state file from before this has none).
    var anchor: Double?
}

/// The cap warning exactly as the menu bar has it, written for other tools that read state.json (the usage
/// band above Claude Code's prompt), so they show this one instead of working out their own from `lastExact`
/// with simpler math and disagreeing. The object is there whenever the meter has worked it out, warning or
/// not: no `capAt` says "not warning", no object at all says a meter from before 1.2 wrote the file.
struct CapWarning: Codable, Equatable {
    enum Leading: String, Codable { case week, fiveHour }
    /// The window that leads the menu bar: the week with no 5-hour limit, the 5-hour window on a plan with one.
    var window: Leading
    /// When the pace reaches the cap: `Snapshot.capWarning`, the held warning the title and ring use
    /// (`Meter.updateWarning`), not a card's raw pace. Left out while the meter isn't warning.
    var capAt: Date?
    /// That window's reset, so a reader can tell which window this was worked out for. Left out when the
    /// meter has no such window to show (no reading yet).
    var resetsAt: Date?
    /// When the meter worked this out. It runs every few seconds; the file is written less often (`needsWrite`).
    var at: Date

    /// A cap time that moved this far is written; a smaller move waits for the next write.
    static let moved: TimeInterval = 300
    /// The file's copy is never left older than this while the app runs, so a reader can tell a meter that
    /// says "no warning" from one that has quit.
    static let refresh: TimeInterval = 600

    /// Whether the file's copy (`saved`) no longer says what this one does: the warning went on or off, moved
    /// to another window or reset, its cap time moved by five minutes, or the copy is ten minutes old (or
    /// dated ahead of a clock since put back). The pace wobbles every tick, and each write is the whole file.
    func needsWrite(over saved: CapWarning?) -> Bool {
        guard let saved else { return true }
        if window != saved.window || (capAt == nil) != (saved.capAt == nil) || !Window.same(resetsAt, saved.resetsAt) { return true }
        if let capAt, let was = saved.capAt, abs(capAt.timeIntervalSince(was)) >= Self.moved { return true }
        let age = at.timeIntervalSince(saved.at)
        return age >= Self.refresh || age < -60
    }
}

/// Every field optional on the way in, so a state file from an older or newer version still
/// loads instead of being replaced by an empty one.
struct PersistedState: Codable {
    var lastExact: ExactReading?
    var checks: [Check]?
    var calibration = Calibration()
    /// Set when the last probe failed: why, and when to try again.
    var probeError: String?
    var probeRetryAt: Date?
    var tapSeen: Date?
    var notified: [String] = []
    /// The separate weekly Fable limit, as Claude Code's usage report last listed it (the probe's limits
    /// don't carry it); when that report was last read, whatever it held; and when it last listed limits
    /// but no Fable one, in a report that can't have been served from Claude Code's cache (which leaves the
    /// per-model limits out): the plan has no Fable limit.
    var fable: Window?
    var fableChecked: Date?
    var fableNone: Date?
    /// The 5-hour reset the usage report last listed ("Current session: … resets …"), nil when it listed
    /// none. The report counts use from everywhere and opens no window, so it is how the meter learns a
    /// window was opened away from this Mac (a cloud session, claude.ai) and that a probe is safe.
    var sessionResets: Date?
    /// Since when the plan has had no 5-hour limit (a verified Ultra account): set once two usage reports in a
    /// row listed the week but no session limit, cleared by the first that lists one again. `noSessionReads`
    /// counts that run, `sessionReadAt` is the report last counted, so one report read twice counts once.
    var fiveHourGoneSince: Date?
    var noSessionReads = 0
    var sessionReadAt: Date?
    /// The menu bar's cap warning, for other tools to read (`CapWarning`, `Meter.shareWarning`). Nothing here reads it back.
    var capWarning: CapWarning?
    /// Claude Code's sign-in as the keychain record last described it (1.4, `SignInRecord`): whether there is
    /// one and when Anthropic ends it. Dates only, never the token.
    var signIn: SignInRecord?
    /// When the signed-out notification went out, so it goes once per sign-out; cleared by the next sign-in.
    var signedOutTold: Date?
    /// The week as the last usage report listed it, for the probe gate with no 5-hour limit. Not saved.
    var reportWeek: Window?
    /// A field was there but wouldn't read, so it fell back to its default. Not saved: it tells the
    /// store to set the file aside before writing the rest back over it.
    var damaged = false
    /// Which fields those were, by key. Not saved: the store takes what the meter had learned (`calibration`,
    /// `checks`) from its backup copy when one of them is here.
    var lost: [String] = []

    enum CodingKeys: String, CodingKey {
        case lastExact, checks, calibration, probeError, probeRetryAt, tapSeen, notified, fable, fableChecked, fableNone, sessionResets
        case fiveHourGoneSince, noSessionReads, sessionReadAt, capWarning, signIn, signedOutTold
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        var bad: [String] = []
        func field<T: Decodable>(_ type: T.Type, _ key: CodingKeys) -> T? {
            do { return try c.decodeIfPresent(type, forKey: key) } catch { bad.append(key.stringValue); return nil }
        }
        lastExact = field(ExactReading.self, .lastExact)
        checks = field([Check].self, .checks)
        calibration = field(Calibration.self, .calibration) ?? Calibration()
        probeError = field(String.self, .probeError)
        probeRetryAt = field(Date.self, .probeRetryAt)
        tapSeen = field(Date.self, .tapSeen)
        notified = field([String].self, .notified) ?? []
        fable = field(Window.self, .fable)
        fableChecked = field(Date.self, .fableChecked)
        fableNone = field(Date.self, .fableNone)
        sessionResets = field(Date.self, .sessionResets)
        fiveHourGoneSince = field(Date.self, .fiveHourGoneSince)
        noSessionReads = field(Int.self, .noSessionReads) ?? 0
        sessionReadAt = field(Date.self, .sessionReadAt)
        // Worked out again within seconds of launch, so one that won't read (another version's shape) is
        // dropped, not a reason to set the whole file aside.
        capWarning = (try? c.decodeIfPresent(CapWarning.self, forKey: .capWarning)) ?? nil
        // Read again from the keychain within seconds of launch, so likewise.
        signIn = (try? c.decodeIfPresent(SignInRecord.self, forKey: .signIn)) ?? nil
        signedOutTold = field(Date.self, .signedOutTold)
        damaged = !bad.isEmpty
        lost = bad
    }
}

/// JSON with dates to the millisecond. Whole-second dates made a re-read reading look newer
/// than its saved copy.
enum JSONCoding {
    private static let frac: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    private static let whole = ISO8601DateFormatter()

    static func encoder(pretty: Bool = false) -> JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .custom { date, encoder in
            var c = encoder.singleValueContainer()
            try c.encode(frac.string(from: date))
        }
        if pretty { e.outputFormatting = [.prettyPrinted, .sortedKeys] }
        return e
    }

    static func decoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .custom { decoder in
            let c = try decoder.singleValueContainer()
            let s = try c.decode(String.self)
            guard let date = parseDate(s) else {
                throw DecodingError.dataCorruptedError(in: c, debugDescription: "not an ISO 8601 date: \(s)")
            }
            return date
        }
        return d
    }

    static func parseDate(_ s: String) -> Date? {
        fastDate(s) ?? frac.date(from: s) ?? whole.date(from: s)
    }

    /// "2026-10-07T04:28:09.123Z" (the fraction optional), the one form this app writes. By hand
    /// because the formatter takes ~50 us a date, a row of the history log has five, and a month
    /// of readings is tens of thousands of rows. Anything else (an offset, a malformed date)
    /// returns nil and goes to the formatters.
    static func fastDate(_ s: String) -> Date? {
        var s = s
        return s.withUTF8 { u -> Date? in
            guard u.count >= 20, u[4] == 45, u[7] == 45, u[10] == 84, u[13] == 58, u[16] == 58 else { return nil }
            func digits(_ at: Int, _ n: Int) -> Int? {
                var v = 0
                for i in at..<(at + n) {
                    let d = Int(u[i]) - 48
                    guard (0...9).contains(d) else { return nil }
                    v = v * 10 + d
                }
                return v
            }
            guard let year = digits(0, 4), let month = digits(5, 2), let day = digits(8, 2),
                  let hour = digits(11, 2), let minute = digits(14, 2), let second = digits(17, 2),
                  (1...12).contains(month), hour < 24, minute < 60, second < 60 else { return nil }
            var i = 19
            var millis = 0
            if u[i] == 46 {
                i += 1
                var places = 0
                while i < u.count, u[i] >= 48, u[i] <= 57 {
                    if places < 3 { millis = millis * 10 + Int(u[i]) - 48; places += 1 }
                    i += 1
                }
                guard places > 0 else { return nil }
                while places < 3 { millis *= 10; places += 1 }
            }
            guard i == u.count - 1, u[i] == 90 else { return nil }
            let leap = (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
            let lengths = [31, leap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
            guard (1...lengths[month - 1]).contains(day) else { return nil }
            // Days since 1970-01-01 (Howard Hinnant's days_from_civil).
            let y = month <= 2 ? year - 1 : year
            let era = (y >= 0 ? y : y - 399) / 400
            let yoe = y - era * 400
            let doy = (153 * (month + (month > 2 ? -3 : 9)) + 2) / 5 + day - 1
            let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
            let days = era * 146097 + doe - 719468
            let whole = days * 86400 + hour * 3600 + minute * 60 + second
            return Date(timeIntervalSince1970: Double(whole) + Double(millis) / 1000)
        }
    }
}

enum Paths {
    static let support: URL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("ClaudeMeter")
    /// Made by whatever writes there, not by looking: a read-only run (the replay, --status) leaves no folder behind.
    static func makeSupport() {
        try? FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
    }
    static var state: URL { support.appendingPathComponent("state.json") }
    static var tap: URL { support.appendingPathComponent("tap.json") }
    static var history: URL { support.appendingPathComponent("history.jsonl") }
    /// The cloud sessions list as last read, and the spend booked from it (`CloudFeed.swift`).
    static var cloud: URL { support.appendingPathComponent("cloud.json") }
}

final class StateStore {
    var state: PersistedState
    /// For `--render` and `--status`: look, never write over the running app's state.
    var readOnly = false

    /// The state file couldn't be read; it's set aside (not overwritten) at the first save.
    private var unreadable = false
    /// The cap warning as the file holds it: what it held at launch, then what each save wrote.
    private(set) var savedWarning: CapWarning?
    /// The file wouldn't read, whole or in part, in words for the footer (`Meter.start`); nil when it read.
    private(set) var recovery: String?
    /// When the backup copy was last written, this run.
    private var backedUpAt: Date?

    /// A copy of the state as last saved: at the first save of each run, then daily (`save`). Read only when
    /// state.json won't read, so a damaged file costs a day of learning at most, not the caps.
    static var backup: URL { Paths.support.appendingPathComponent("state.backup.json") }
    // In words for the footer (`Meter.damagedNotice` adds that the file is kept) and `--status`.
    static let startedOverNotice = "Claude Meter's saved state was damaged, so it started over: the caps are learned "
        + "again from the next readings."
    static let partNotice = "Part of Claude Meter's saved state couldn't be read, so that part started over."
    static func backupNotice(_ from: Date) -> String {
        "Claude Meter's saved state was damaged, so it went back to its copy from \(Fmt.when(from))."
    }
    static func partBackupNotice(_ from: Date) -> String {
        "Part of Claude Meter's saved state couldn't be read, so that part came from its copy from \(Fmt.when(from))."
    }
    static func learnedNotice(_ from: Date) -> String { "What it had learned came from its copy from \(Fmt.when(from))." }
    /// What a part-read file may take from the copy: learned over days, and nothing an older value can repeat or undo.
    private static let learned = [PersistedState.CodingKeys.calibration.stringValue, PersistedState.CodingKeys.checks.stringValue]

    /// The backup copy and when it was written, if it reads whole.
    private static func readBackup() -> (state: PersistedState, at: Date)? {
        guard let data = try? Data(contentsOf: backup),
              let copy = try? JSONCoding.decoder().decode(PersistedState.self, from: data), !copy.damaged else { return nil }
        let at = (try? backup.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        return (copy, at ?? Date())
    }

    init() {
        var part = false
        do {
            let data = try Data(contentsOf: Paths.state)
            if let saved = try? JSONCoding.decoder().decode(PersistedState.self, from: data) {
                state = saved
                // What read is kept; the file as it was is set aside at the first save, not overwritten.
                unreadable = saved.damaged
                part = saved.damaged
            } else {
                state = PersistedState()
                unreadable = true
            }
        } catch {
            state = PersistedState()
            // No file yet is a first launch. Any other failure (a permission, a disk error) is a file
            // that's there but couldn't be read: set it aside at the first save, don't overwrite it.
            let missing = (error as NSError).domain == NSCocoaErrorDomain
                && (error as NSError).code == NSFileReadNoSuchFileError
            unreadable = !missing
        }
        // The last good copy beats starting over. A file that read in part keeps what read: that is newer than the
        // copy, and rolling back the alerts sent or the 5-hour switch would repeat or undo them. Only what the meter
        // had learned (the caps, its accuracy record) comes from the copy when that part is what wouldn't read:
        // without this the first save, seconds after launch, wrote the state with no caps over the copy that still
        // had them. Read only: nothing is written here (`--status` and the renders make a store too).
        if part {
            recovery = Self.partNotice
            if state.lost.contains(where: Self.learned.contains), let copy = Self.readBackup() {
                if state.lost.contains(Self.learned[0]) { state.calibration = copy.state.calibration }
                if state.lost.contains(Self.learned[1]) { state.checks = copy.state.checks }
                recovery = state.lost.allSatisfy(Self.learned.contains) ? Self.partBackupNotice(copy.at)
                                                                        : Self.partNotice + " " + Self.learnedNotice(copy.at)
            }
        } else if unreadable {
            if let copy = Self.readBackup() {
                state = copy.state
                recovery = Self.backupNotice(copy.at)
            } else {
                recovery = Self.startedOverNotice
            }
        }
        let now = Date()
        // A reading dated in the future would block every later one; drop it and take a new one.
        if let at = state.lastExact?.at, at > now.addingTimeInterval(60) { state.lastExact = nil }
        if let at = state.calibration.updatedAt, at > now.addingTimeInterval(60) { state.calibration.updatedAt = nil }
        if let at = state.probeRetryAt, at > now.addingTimeInterval(3600) { state.probeRetryAt = nil }
        if let at = state.fableChecked, at > now.addingTimeInterval(60) { state.fableChecked = nil }
        if let at = state.fableNone, at > now.addingTimeInterval(60) { state.fableNone = nil }
        if let at = state.fable?.at, at > now.addingTimeInterval(60) { state.fable = nil }
        // No 5-hour window resets more than five hours out.
        if let at = state.sessionResets, at > now.addingTimeInterval(5 * 3600 + 60) { state.sessionResets = nil }
        // A check dated ahead of the clock would hold off new checks for its window until the clock caught up.
        state.checks?.removeAll { $0.at > now.addingTimeInterval(60) }
        savedWarning = state.capWarning
        pruneNotified()
    }

    /// Notification keys carry the window's reset epoch; old windows can go.
    func pruneNotified(now: Date = Date()) {
        let cutoff = now.addingTimeInterval(-8 * 86400).timeIntervalSince1970
        state.notified.removeAll { key in
            let parts = key.split(separator: "|")
            return parts.count > 1 && (Double(parts[1]) ?? 0) < cutoff
        }
    }

    func save() {
        guard !readOnly, let data = try? JSONCoding.encoder(pretty: true).encode(state) else { return }
        if unreadable {
            let stamp = Int(Date().timeIntervalSince1970)
            do {
                try FileManager.default.moveItem(at: Paths.state,
                                                 to: Paths.support.appendingPathComponent("state.unreadable-\(stamp).json"))
            } catch {
                // Couldn't set it aside: leave it be rather than write over it.
                if FileManager.default.fileExists(atPath: Paths.state.path) { return }
            }
            unreadable = false
        }
        Paths.makeSupport()
        guard (try? data.write(to: Paths.state, options: .atomic)) != nil else { return }
        savedWarning = state.capWarning
        let now = Date()
        if backedUpAt.map({ now.timeIntervalSince($0) >= 86400 || now < $0 }) ?? true,
           (try? data.write(to: Self.backup, options: .atomic)) != nil {
            backedUpAt = now
        }
    }
}

/// Reads what claude-meter-tap saved from Claude Code's statusline input. Anything else
/// holding an exact reading can drop one here too, naming itself in `source`.
enum TapFile {
    static func read() -> ExactReading? {
        guard let data = try? Data(contentsOf: Paths.tap),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rawAt = (obj["at"] as? NSNumber)?.doubleValue,
              let limits = obj["rate_limits"] as? [String: Any] else { return nil }

        // Seconds or milliseconds, kept to the millisecond as state is saved: finer than that,
        // the same reading would look newer than its saved copy after every relaunch.
        func seconds(_ value: Double) -> Double { ((value > 1e11 ? value / 1000 : value) * 1000).rounded(.down) / 1000 }
        func window(_ key: String) -> Window? {
            guard let w = limits[key] as? [String: Any],
                  let pct = (w["used_percentage"] as? NSNumber)?.doubleValue,
                  let resets = (w["resets_at"] as? NSNumber)?.doubleValue else { return nil }
            return Window(pct: pct, resetsAt: Date(timeIntervalSince1970: seconds(resets)))
        }
        let source = obj["source"] as? String ?? "tap"
        let reading = ExactReading(at: Date(timeIntervalSince1970: seconds(rawAt)), source: source,
                                   fiveHour: window("five_hour"), weekly: window("seven_day"))
        return reading.fiveHour == nil && reading.weekly == nil ? nil : reading
    }
}
