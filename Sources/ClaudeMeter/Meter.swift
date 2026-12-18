import AppKit
import ServiceManagement

enum Level: Comparable { case normal, warn, critical }

struct PacePoint {
    let at: Date
    let pct: Double
}

struct WindowView {
    var title: String
    var pct: Double
    var resetsAt: Date?
    /// True when the number is an exact reading with nothing estimated on top.
    var exact: Bool
    /// When this window was last measured exactly.
    var asOf: Date?
    var projection: String?
    var projectionWarn = false
    /// No window open: the next message starts one.
    var idle = false
    /// How far past estimates for this window have been from the exact readings that followed:
    /// "±0.7" for the card, and a sentence for its tooltip.
    var accuracy: String?
    var accuracyDetail: String?
    /// The window so far, and where the current pace takes it.
    var start: Date?
    var series: [PacePoint] = []
    var pace: [PacePoint] = []
    /// Where the current pace lands at the reset, and when it hits the cap if that comes first.
    var atReset: Double?
    var capAt: Date?
    /// Weekly only: the same at the average pace, and what's left per day to last to reset.
    var averagePerDay: Double?
    var averageAtReset: Double?
    var averageRunsOut: Date?
    var budget: String?
    var budgetWarn = false
    /// Set when Anthropic reset this window's usage before its time: it counts from then.
    var restartedAt: Date?
    /// Readings keep arriving but none has measured this window for ten minutes (a probe left it
    /// out; they come every minute), so its % is the last measurement plus this Mac's spend since, which says nothing if
    /// Anthropic reset it in between. No alert is raised from it; it is raised once it is measured.
    /// So is a window that lapsed since the last reading: the one open now is this Mac's spend alone.
    var stale = false
    /// Claude Code was signed out at the last probe and nothing has measured this window lately, so any
    /// % here would be a guess (an idle ~0% looks like a reading). The card says so instead of a number.
    var blind = false

    /// From the whole percent shown, so "70%" is never drawn in the colour of 69.
    var level: Level {
        let shown = pct.rounded()
        return shown >= 90 ? .critical : shown >= 70 ? .warn : .normal
    }
}

/// A session spending right now.
struct Burn: Identifiable {
    let id: String
    let name: String
    let model: String
    let perHour: Double
    /// Points of the 5-hour window (the week, with no 5-hour limit) per hour, once a cap is known.
    let pctPerHour: Double?
    /// When the session started ("started 9:41 PM"), else when it last ran ("18m"), set only while
    /// another row shows the same name.
    var tag: String? = nil
    /// A cloud session (a project thread, claude.ai/code), from the sessions list: its cost rose in the last
    /// 15 minutes (1.4). The row says "Cloud session" under the name.
    var cloud = false
}

/// How fast Claude is being used right now, for the burn-rate dial (1.5): the last 15 minutes as a rate, this
/// Mac's turns and the cloud sessions' cost together, the way Burning now counts them, and the busiest 15
/// minutes of the last 7 days, which is what a full dial means. The sessions list gives a cloud session's
/// dollars, never its tokens, so the tokens are this Mac's alone and the needle goes by dollars: a dial on
/// tokens would sit at rest while the cloud burns.
struct BurnRate: Equatable {
    /// Whether cloud sessions are in the numbers: the setting is off, the list is read, or it isn't answering.
    enum Cloud {
        case off, counted, notRead

        /// Off: the setting is, so nothing is in the ledger. Not read: the list has never answered, or not for
        /// half an hour (`Snapshot.cloudGap`). A cloud that isn't read is never shown as a cloud at rest.
        static func state(on: Bool, known: Bool, gap: Bool) -> Cloud {
            !on ? .off : known && !gap ? .counted : .notRead
        }
    }

    /// Dollars an hour at pay-as-you-go prices, this Mac and the cloud sessions together.
    var perHour = 0.0
    /// The cloud sessions' part of it.
    var cloudPerHour = 0.0
    /// This Mac's tokens a minute: input, output and cache, as Today's "tok" counts them.
    var macTokensPerMinute = 0.0
    /// Points of the 5-hour window (the week, with no 5-hour limit) an hour, once a cap is known.
    var pctPerHour: Double?
    /// The busiest whole quarter-hour of the last 7 days, as the same rate: this Mac and the cloud together.
    var peakPerHour = 0.0
    var cloud = Cloud.off

    /// A full dial is never less than this, so a first quiet week doesn't pin the needle on a few dollars.
    static let floorPerHour = 20.0

    var macPerHour: Double { max(0, perHour - cloudPerHour) }
    /// What a full dial stands for: the busiest quarter-hour, the rate right now if that is higher, or the floor.
    var fullPerHour: Double { max(peakPerHour, perHour, Self.floorPerHour) }
    /// The full dial is the floor: nothing in the last 7 days was busier.
    var atFloor: Bool { fullPerHour == Self.floorPerHour }

    /// Where the needle sits, 0 to 1.
    var fraction: Double { min(1, max(0, perHour / fullPerHour)) }
}

/// A session idle long enough to stop burning, whose prompt cache will expire before long.
/// Its next message after that re-writes the whole context instead of reading it from cache.
struct Cooling: Identifiable {
    let id: String
    let name: String
    let coldAt: Date
    /// What the next message would cost on top of a warm one, once the cache is cold.
    let extra: Double
    let extraPct: Double?
    /// When the session started ("started 9:41 PM"), else when it last ran ("18m"), set only while
    /// another row shows the same name.
    var tag: String? = nil
    /// The model of its last turn ("Opus 5.5"), for its mascot's colour.
    var model = ""
}

/// A session eating the 5-hour window fast enough to look like a runaway loop.
struct Runaway: Identifiable {
    let id: String
    let name: String
    /// Points of the 5-hour window used in the last 30 minutes, or of the week with no 5-hour limit.
    let pct: Double
    /// Points of the week, said instead when the plan has no 5-hour limit.
    var weekPct: Double?

    /// "34% of the 5-hour window", or "2% of the week" with no 5-hour limit.
    var share: String {
        weekPct.map { "\(Fmt.pct($0)) of the week" } ?? "\(Fmt.pct(pct)) of the 5-hour window"
    }
}

/// A project's share of the weekly limit, or a cloud session title's ("Cloud: …", `cloud` set).
struct Share: Identifiable {
    let id: String
    let pct: Double
    let cost: Double
    var cloud = false
}

struct Row: Identifiable {
    let id: String
    let cost: Double
    let tokens: Int
    /// A cloud session title in Today ("Cloud: …"), not a project on this Mac (1.3).
    var cloud = false
}

struct DayBar: Identifiable {
    var id: Date { day }
    let day: Date
    /// This Mac's spend that day and the cloud sessions' together (the cloud's since 1.3).
    let cost: Double
    /// The cloud sessions' part of it.
    var cloud = 0.0
}

/// The Fable card: Anthropic's separate weekly Fable limit, and your Fable use on this Mac and in the
/// cloud sessions.
struct FableView {
    /// The limit as last read, exact as of then. Nil when none is known for the week.
    var limit: WindowView?
    /// Claude Code's usage report lists no Fable limit: the plan has none, so Fable only counts in
    /// the overall limits.
    var noLimit = false
    /// Fable spend in the open 5-hour window and this week, and as points of each window once its cap is
    /// known. Nil where the window isn't known. This Mac's turns, and (1.3) what cloud sessions on Fable
    /// spent, while the sessions list is read (`cloud`).
    var fiveHourCost: Double?
    var fiveHourPts: Double?
    var weekCost: Double?
    /// This Mac's tokens only: the sessions list gives a session's cost, not its tokens.
    var weekTokens = 0
    var weekPts: Double?
    var todayCost = 0.0
    /// The cloud sessions count in the numbers above (Cloud sessions is on and the list has answered), so
    /// the card's line says "This Mac + cloud", not "This Mac".
    var cloud = false
    /// The cloud sessions' part of `weekCost`, for the tooltip.
    var weekCloud = 0.0
    /// The sessions list has stopped answering (`Snapshot.cloudGap`): with no cloud dollars in the week's
    /// number the line says "This Mac", which is all it then counts.
    var cloudGap = false
}

struct Snapshot {
    var loaded = false
    var noFiveHourLimit = false
    var fiveHour: WindowView?
    var weekly: WindowView?
    var extras: [WindowView] = []
    var fable: FableView?
    var calibrated = false
    var burning: [Burn] = []
    /// The burn-rate dial's numbers (1.5): the last 15 minutes as a rate, and what a full dial means.
    var burnRate = BurnRate()
    var runaways: [Runaway] = []
    var cooling: [Cooling] = []
    var weekShares: [Share] = []
    /// Weekly % neither the logs nor the cloud sessions list account for ("Other"): claude.ai chat, the
    /// phone, other machines.
    var weekElsewhere: Double?
    /// This week at pay-as-you-go prices, for the weekly card's line and History.
    var weekValue: WeekValue?
    /// The Console API credits card, while a balance is typed in.
    var credits: CreditsView?
    /// claude.ai usage credits (extra usage and the prepaid balance), once read and ever in use.
    var planCredits: PlanCredits.Reading?
    /// Anthropic's split of this week by app (Claude Code, Chats, Cowork, Claude Duet), from the same read.
    var weekSurfaces: [PlanCredits.Surface]?
    /// Set while the pace of the window that leads the menu bar (the 5-hour window, or the week with no 5-hour
    /// limit) hits the cap before the reset: when (the reset itself while the warning holds on a pace that lands
    /// just under it).
    var capWarning: Date?
    /// Today's spend: this Mac's turns and (1.3) the cloud sessions' together.
    var todayCost = 0.0
    /// The cloud sessions' part of `todayCost`: 0 with Cloud sessions off, or none today.
    var todayCloud = 0.0
    /// This Mac's alone: the sessions list gives no tokens, and the cache is this Mac's.
    var todayTokens = 0
    var cacheHit: Double?
    var projects: [Row] = []
    var models: [Row] = []
    var daily: [DayBar] = []
    var probing = false
    /// The footer's words for a probe that failed (`Meter.probeStatus`): what happened in plain words, and
    /// under it when the next try is. Nil while probes work, and for a sign-out (it has its own notice).
    var probeStatus: String?
    /// Set while no probe can run until you fix something (Claude Code missing, or not starting): the card
    /// that waits for a reading says this instead of "One comes with your next message."
    var probeBlocked: String?
    var tapSeen: Date?
    /// Any exact reading at all, so the empty 5-hour card doesn't read like a first install.
    var hasReading = false
    /// Set to the last exact reading's time while Claude Code is in use but no exact reading has come
    /// for an hour: the probe and the statusline have stopped working (an update, a sign-out), and
    /// every number is an estimate. With the probe's last error, if it had one.
    var readingsStoppedSince: Date?
    var probeError: String?
    /// Claude Code's sign-in (1.4): fine, ending soon, or signed out, and a sign-in started from the button.
    var signIn = SignInView()
    /// Cloud sessions is on and was read before, but the sessions list hasn't answered since this time, at
    /// least half an hour ago (signed out, offline, an error): the dollars since then are this Mac's alone.
    var cloudGap: Date?
    var menuTitle = "Claude"
    var menuPct: Double = 0
    var level: Level = .normal
}

/// Joins exact readings (sparse) with the local logs (continuous). Between readings,
/// a window's % moves by logged spend divided by the calibrated cap.
@MainActor
final class Meter: ObservableObject {
    @Published private(set) var snapshot = Snapshot()
    @Published private(set) var launchAtLogin = SMAppService.mainApp.status == .enabled
    @Published var loginError: String? // settable for the renders' fixtures (`Preview`)
    /// A one-off message for the footer, e.g. when notifications are switched off in System Settings.
    @Published var notice: String?
    /// The shortcut's own message (keys taken by another app), apart from `notice`, so neither
    /// replaces the other.
    @Published var hotkeyNotice: String?

    static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
    @Published var showWeeklyInTitle = UserDefaults.standard.bool(forKey: "showWeeklyInTitle") {
        didSet { UserDefaults.standard.set(showWeeklyInTitle, forKey: "showWeeklyInTitle"); recompute() }
    }
    @Published var notificationsOn = UserDefaults.standard.object(forKey: "notifications") as? Bool ?? true {
        didSet { UserDefaults.standard.set(notificationsOn, forKey: "notifications") }
    }
    @Published var plan = Plan(rawValue: UserDefaults.standard.string(forKey: "plan") ?? "") ?? .max5x {
        didSet { UserDefaults.standard.set(plan.rawValue, forKey: "plan") }
    }
    @Published var hotkeyOn = UserDefaults.standard.object(forKey: "hotkey") as? Bool ?? true {
        didSet { UserDefaults.standard.set(hotkeyOn, forKey: "hotkey") }
    }
    /// Reads the cloud sessions list (right-click → Cloud sessions). Off, the numbers are as before v0.9.26.
    @Published var cloudOn = UserDefaults.standard.object(forKey: CloudSessions.settingKey) as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(cloudOn, forKey: CloudSessions.settingKey)
            if started { cloud.setEnabled(cloudOn) }
            takeCloud()
            recompute()
        }
    }

    private let index = LogIndex()
    private let queue = DispatchQueue(label: "claude-meter.logs", qos: .utility)
    /// Made on first use, so the replay's meter never reads cloud.json.
    private lazy var cloud = CloudFeed()
    /// Console API credits: the balance you typed in and the cost report read against it.
    private(set) lazy var credits = CreditsFeed()
    private var started = false
    /// What the cloud sessions spent (the feed's ledger), sorted by when it was booked. Empty with the
    /// setting off. Counted with this Mac's turns wherever the meter turns spend into %: calibration, the
    /// estimate between readings and the pace. Internal for the replay's synthetic checks.
    var cloudSpend: [CloudSpend] = [] {
        didSet { heldBurnPeak = nil }
    }
    /// The list has answered at least once, so the week's cloud part is a number, not unknown.
    var cloudKnown = false
    /// When the list last answered (`CloudStore.readAt`), for `Snapshot.cloudGap`.
    var cloudReadAt: Date?
    /// The sessions list is asked every 5 minutes; this long without an answer and the numbers say so.
    static let cloudGapAfter: TimeInterval = 1800
    /// Runs Claude Code's sign-in from the "Sign in again" buttons. The real command is wired only in
    /// `start` (the running app); the replay sets a stand-in, and a render has none.
    private(set) lazy var signInRunner: SignInRunner = {
        let runner = SignInRunner()
        runner.clock = { [weak self] in self?.clock() ?? Date() }
        runner.onChange = { [weak self] in self?.recompute() }
        runner.onSignedIn = { [weak self] in self?.signInFinished() }
        return runner
    }()
    /// What reads the sign-in's dates from the keychain record; swapped where the keychain can't be asked.
    var signInRead: @Sendable () -> Credentials.Status? = { Credentials.status() }
    private var signInChecking = false
    private var signInCheckedAt: Date?
    /// Until when the keychain is looked at every 15 seconds: a sign-in was just started in Terminal.
    private var signInWatchUntil: Date?
    private var signInSavedAt: Date?
    /// Opens the dropdown on the Usage tab, where the sign-in notice and its button are (set by the app):
    /// for a click on a sign-in notification, and the menus' "Sign in again…".
    var showSignIn: (() -> Void)?
    /// What time it is. Only the replay test sets it, to step the meter through the past.
    var clock: () -> Date = Date.init
    /// Where the logs start (`LogIndex.coveredFrom`).
    var coveredFrom = Date.distantPast
    // Internal rather than private where the replay test (Replay.swift) drives the meter.
    let store = StateStore()
    private lazy var notifier = Notifier(store: store)
    /// Sorted by time. `spent[i]` is the cost of `turns[..<i]`, so any range costs two lookups.
    var turns: [Turn] = [] {
        didSet {
            var running = 0.0
            spent = [0] + turns.map { running += $0.cost; return running }
            firstTurnAt = nil
            heldBurnPeak = nil
        }
    }
    private var spent: [Double] = [0]
    /// The busiest quarter-hour of the last 7 days (`burnPeak(_:)`), kept until the turns, the cloud entries or
    /// the quarter-hour change: the dial asks on every recompute.
    private var heldBurnPeak: (quarter: Int, covered: Date, perHour: Double)?
    /// Each session's first turn, built once per change to `turns` (`tagSharedNames`), not by scanning
    /// every turn for every same-named row on every recompute.
    private var firstTurnAt: [String: Date]?
    private var names: [String: String] = [:]
    /// When this meter first had its logs to look at (its clock, so the replay's too): the readings-stopped
    /// alert doesn't count time it wasn't running.
    private var watchingSince: Date?
    var loaded = false
    private var scanning = false
    private var tapMTime: Date?
    private var probing = false
    private var timer: Timer?
    var quiet = false
    /// Cap warning, with some hysteresis so a wobbling pace doesn't flip the menu bar every tick.
    private var warningOn = false
    private var warningWindow: Date?
    /// Made-up readings that stand in for the history log, in time order. Only the replay's synthetic checks set
    /// it (the average pace and History's windows read the log, and the real one holds nothing near their dates).
    var historyOverride: [ExactReading]?
    /// The history log, read incrementally: readings so far, and how far the file was read.
    private var historyReadings: [ExactReading] = []
    private var historyEnd: UInt64 = 0
    private var historyFile: UInt64?
    /// Uptime of the last history compaction: at launch, then daily, since the app runs for weeks.
    private var compactedAt: TimeInterval = 0
    /// When the last probe was launched, whatever it came to. New activity has to be after this to
    /// call for another, or an answer that was turned away would be asked for again every minute.
    private var lastProbe: Date?
    /// Probes that failed in a row, for the retry wait.
    private var probeFailures = 0
    /// What takes a reading; swapped for a fake where the probe can't be run.
    var probe: () async -> Probe.Outcome = { await Probe.run() }
    /// What reads the usage report for the Fable limit; swappable like `probe`.
    var usage: () async -> Probe.UsageOutcome = { await Probe.usage() }
    private var fableRunning = false
    private var fableLaunched: Date?
    private var fableFailures = 0
    private var fableRetryAt: Date?

    private static let fiveHours: TimeInterval = 5 * 3600
    private static let week: TimeInterval = 7 * 86400
    private static let logSpan: TimeInterval = 8 * 86400
    static let burnLookback: TimeInterval = 900 // internal for the replay's synthetic checks
    /// An exact reading at most this often, and only after new activity.
    private static let probeEvery: TimeInterval = 60
    /// The usage report, for the Fable limit: this often while Fable is in use on this Mac, and while it isn't.
    private static let fableEveryBusy: TimeInterval = 300
    private static let fableEveryQuiet: TimeInterval = 1800
    /// The usage report this often while no 5-hour window is known to be open: it is what shows a window
    /// opened away from this Mac, and until one is seen the meter can't probe.
    private static let reportEveryIdle: TimeInterval = 300
    /// After the Fable week rolls over, a report without the Fable line may be one served from Claude Code's
    /// cache for this long; after it, the plan has no Fable limit.
    private static let cachedReportsFor: TimeInterval = 86400
    /// A single session using this much of the 5-hour window within 30 minutes is flagged.
    private static let runawayPct: Double = 20
    /// The same, as points of the week, when the plan has no 5-hour limit.
    private static let runawayWeekPct: Double = 5
    /// The cards' titles, which the alerts are also filed under.
    static let fiveHourTitle = "5-hour window"
    static let weeklyTitle = "Weekly · all models"
    static let fableTitle = "Weekly · Fable"
    /// Bump when the cost of a turn changes meaning, so calibration relearns instead of drifting.
    /// 2: the largest copy of each turn counts (0.8).
    /// Not for a price change on a model that is a sliver of the spend (Haiku 5.5 in 0.9.2 was 0.1% of
    /// the tokens, $1.44 against $3.71 over a week): relearning both caps would show for hours to fix
    /// a change smaller than their rounding.
    private static let costBasis = 2
    /// The weekly cap's own basis (bump it with `costBasis` too), bumped alone to relearn only it. 3: a stale drop-in faked an early reset
    /// on Oct 12 (see `absorb`), and counting the week from there taught a cap of $150 instead of four figures.
    private static let weekBasis = 3

    /// A 5-hour window opens at its first message rounded down to the 10-minute mark (every
    /// window in the history log starts on :x0:00, 0-9 minutes before its first message).
    private static func windowOpening(_ firstMessage: Date) -> Date {
        Date(timeIntervalSince1970: (firstMessage.timeIntervalSince1970 / 600).rounded(.down) * 600)
    }
    // The footer's words (internal for the renders' fixtures). Each says what is going on and what, if anything, to do;
    // they stay up a while, so none says "just opened".
    static let blockedNotice =
        "Notifications are blocked for Claude Meter. Turn them on in System Settings → Notifications → Claude Meter."
    static let loadingNotice = "Still reading your Claude Code logs. Try Sync again in a moment."
    /// Only on a plan with a 5-hour limit. With none, a probe opens nothing, so Sync just takes a reading
    /// (`mayProbe`) and there is nothing to say: 1.4 said "No 5-hour window is open" on a plan that has none.
    static let noWindowNotice =
        "No 5-hour window is open, and syncing now would open one. It syncs by itself once one opens, here or elsewhere."
    static let loginApprovalNotice =
        "Open at login is waiting for your OK: turn Claude Meter on in System Settings → General → Login Items."
    /// What happened to each saved file that wouldn't read, and that it was kept: nil when they all read.
    static func damagedNotice(_ parts: [String?]) -> String? {
        let parts = parts.compactMap { $0 }
        guard !parts.isEmpty else { return nil }
        return (parts + [parts.count > 1 ? "Both damaged files are kept, not deleted." : "The damaged file is kept, not deleted."])
            .joined(separator: " ")
    }
    /// A footer notice that only informs (Sync has nothing to do yet), not a problem: drawn gray (`FooterView`).
    static func isInformation(_ notice: String) -> Bool { [loadingNotice, noWindowNotice].contains(notice) }

    /// The footer's words for a failed probe: the failure in plain words (`Probe.plain`), and on a line of its
    /// own when the next try is. `error` is the probe's own text, which is what stays in `state.json`.
    static func probeStatus(_ error: String, retryAt: Date?, now: Date) -> String {
        let retry = retryAt.map { $0 > now ? "Tries again at \(Fmt.when($0))." : "Tries again with your next message." }
        return [Probe.plain(error), retry].compactMap { $0 }.joined(separator: "\n")
    }

    func start() {
        _ = notifier // set as the notification delegate before anything is posted
        notifier.onSignInClick = { [weak self] in self?.showSignIn?() }
        started = true
        signInRunner.launch = SignInRunner.claude
        cloud.onChange = { [weak self] in
            self?.takeCloud()
            self?.recompute()
        }
        cloud.setEnabled(cloudOn)
        takeCloud()
        // A saved file that wouldn't read is kept, never written over (`StateStore`, `CloudSessions.save`): say so.
        if let words = Self.damagedNotice([store.recovery, cloudOn && CloudSessions.damaged ? CloudSessions.damagedNotice : nil]) {
            notice = words
        }
        credits.onChange = { [weak self] in
            guard let self else { return }
            if let r = credits.plan {
                noteSessionLimit(r.sessionLimit, at: r.at)
                // A week above the last reading starts a probe (`windowOpen`); this read is a plain GET,
                // far cheaper than the `claude -p /usage` report that otherwise had to look every 5 minutes.
                if noFiveHourLimit, let w = r.week, store.state.reportWeek.map({ $0.at ?? .distantPast < r.at }) ?? true {
                    store.state.reportWeek = w
                }
            }
            recompute()
        }
        // Here rather than on the log queue: readings are appended on the main actor, and one
        // landing between compact's read and its rename would be lost.
        HistoryLog.compact()
        compactedAt = ProcessInfo.processInfo.systemUptime
        let index = self.index
        queue.async { index.loadCache() }
        tick()
        timer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        timer?.tolerance = 3 // let macOS batch the wake-up with others
    }

    /// Saves the log index so the next launch starts warm. Behind a first full scan that could
    /// take a while, so quitting (or logging out) waits two seconds at most.
    func shutdown() {
        signInRunner.cancel() // not left waiting on a browser with no meter to tell
        let index = self.index
        let saved = DispatchSemaphore(value: 0)
        queue.async {
            index.saveCache(force: true)
            saved.signal()
        }
        _ = saved.wait(timeout: .now() + 2)
    }

    /// One synchronous pass for `--render`: no timer, no notifications, no network, and
    /// nothing written over the running app's files.
    func loadOnce() {
        quiet = true
        store.readOnly = true
        index.loadCache()
        index.refresh()
        take(from: index)
        loaded = true
        takeCloud() // cloud.json as the running app left it, read only
        readTap()
        recompute()
    }

    private func tick() {
        let uptime = ProcessInfo.processInfo.systemUptime
        if uptime - compactedAt > 86400 {
            HistoryLog.compact()
            compactedAt = uptime
        }
        scan()
        if loaded {
            readTap()
            sync(force: false)
        }
        cloud.tick()
        credits.tick()
        signInRunner.tick(now: clock())
        checkSignIn(now: clock())
    }

    /// The feed's ledger, or nothing with the setting off.
    private func takeCloud() {
        guard cloudOn else {
            cloudSpend = []
            cloudKnown = false
            cloudReadAt = nil
            return
        }
        cloudSpend = cloud.store.ledger.sorted { $0.at < $1.at }
        cloudKnown = cloud.store.readAt != nil
        cloudReadAt = cloud.store.readAt
    }

    // MARK: Sign-in (1.4)

    /// The "Sign in again" buttons: runs Claude Code's own sign-in (`SignInRunner`), which opens its page in
    /// the browser. Nothing happens in a render or the replay unless a stand-in command was set.
    func signInAgain() { signInRunner.start() }

    func cancelSignIn() { signInRunner.cancel() }

    /// The fallback when the sign-in didn't finish from the button: Terminal, with the command running.
    /// The keychain is then looked at every 15 seconds for ten minutes, so the new sign-in is seen at once.
    func signInInTerminal() {
        guard started else { return }
        if SignInRunner.openInTerminal() {
            signInRunner.reset()
            signInWatchUntil = clock().addingTimeInterval(600)
        } else {
            notice = "Couldn't open Terminal. Open it yourself and run \(SignInView.command)."
        }
    }

    /// The command said it signed in: read the keychain record again now. What that finds (`takeSignIn`)
    /// starts the re-reads.
    private func signInFinished() {
        guard started else { return }
        Credentials.forget()
        checkSignIn(now: clock(), force: true)
    }

    /// Looks at the keychain record's dates: every 5 minutes, every minute while signed out (so a sign-in
    /// made in Terminal is noticed), every 15 seconds right after one was started there. Off the main thread:
    /// it runs `/usr/bin/security`.
    private func checkSignIn(now: Date, force: Bool = false) {
        guard started else { return }
        // One look at a time; a look that hasn't come back in two minutes (the keychain waiting on a prompt)
        // doesn't hold the next one off for good.
        if signInChecking, let last = signInCheckedAt, last <= now, now.timeIntervalSince(last) < 120 { return }
        let watching = signInWatchUntil.map { now < $0 } ?? false
        let every: TimeInterval = watching ? 15 : snapshot.signIn.phase == .out ? 60 : 300
        if !force, let last = signInCheckedAt, last <= now, now.timeIntervalSince(last) < every { return }
        signInCheckedAt = now
        signInChecking = true
        let read = signInRead
        Task {
            let status = await withCheckedContinuation { c in
                DispatchQueue.global(qos: .utility).async { c.resume(returning: read()) }
            }
            signInChecking = false
            takeSignIn(status, at: clock())
        }
    }

    /// Files what the keychain record says. Nil (the keychain didn't answer) leaves what was known. A sign-in
    /// that is new (signed in after being signed out, or an end date later than the one held) starts
    /// everything that needs it reading again. Internal for the replay's synthetic checks.
    func takeSignIn(_ status: Credentials.Status?, at now: Date) {
        guard let status else { return }
        let was = store.state.signIn
        func out(_ signedIn: Bool, _ ends: Date?) -> Bool { !signedIn || (ends.map { $0 <= now } ?? false) }
        let wasOut = was.map { out($0.signedIn, $0.ends) } ?? (store.state.probeError.map(Probe.isSignedOut) ?? false)
        let isOut = out(status.signedIn, status.ends)
        var record = SignInRecord(signedIn: status.signedIn, ends: status.ends, ended: status.ended, checkedAt: now)
        if isOut {
            // Since its own end, when the record still says when that was; else since the meter first saw it gone.
            record.outSince = status.ends.flatMap { $0 <= now ? $0 : nil } ?? was?.outSince ?? now
        }
        store.state.signIn = record
        let later = was?.ends.flatMap { old in status.ends.map { $0.timeIntervalSince(old) > 3600 } } ?? false
        if !isOut, wasOut || later { signedInAgain(now) }
        // Saved when something changed, and at least every 15 minutes so `--status` can say when it last looked.
        var same = record
        same.checkedAt = was?.checkedAt ?? now
        if same != was || signInSavedAt.map({ now.timeIntervalSince($0) >= 900 || now < $0 }) ?? true {
            signInSavedAt = now
            store.save()
        }
        recompute()
    }

    /// A new sign-in: forget that the probe said signed out, and read at once what was waiting on it (the
    /// cloud sessions list, the usage and credits read, the usage report, and a probe if its gate allows one;
    /// never one that would open a window).
    private func signedInAgain(_ now: Date) {
        if let error = store.state.probeError, Probe.isSignedOut(error) {
            store.state.probeError = nil
            store.state.probeRetryAt = nil
        }
        store.state.signedOutTold = nil
        probeFailures = 0
        fableFailures = 0
        fableRetryAt = nil
        signInWatchUntil = nil
        guard started else { return }
        cloud.pollSoon()
        cloud.tick()
        credits.pollPlanSoon()
        credits.tick()
        if loaded {
            refreshFable(force: true, now: now)
            sync(force: false)
        }
    }

    /// The sign-in in words, from the keychain record and the probe's own word. Signed out when the record
    /// says so or its end has passed, or (the record saying nothing against it) when the probe failed signed
    /// out. Internal for the replay's synthetic checks.
    func signInView(_ now: Date) -> SignInView {
        var v = SignInView.make(record: store.state.signIn,
                                probeSignedOut: store.state.probeError.map(Probe.isSignedOut) ?? false, now: now)
        v.run = signInRunner.run
        v.cloudOn = cloudOn
        return v
    }

    /// Called when the dropdown opens, so it never shows data up to a tick old.
    /// Open at login can change under us (System Settings > Login Items), so the menu asks first.
    func refreshLaunchAtLogin() {
        launchAtLogin = SMAppService.mainApp.status == .enabled
        // Approved in System Settings since: the red line asking for it no longer holds.
        if launchAtLogin, loginError == Self.loginApprovalNotice { loginError = nil }
    }

    func refreshNow() {
        refreshLaunchAtLogin()
        recompute()
        scan()
    }

    /// A new balance from the dialog, or none; read against the cost report at once.
    func setCredits(_ a: CreditAnchor?) {
        credits.set(a)
    }

    func testNotification() {
        notifier.test { [weak self] allowed in
            self?.notice = allowed ? nil : Self.blockedNotice
            if !allowed, let pane = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") {
                NSWorkspace.shared.open(pane)
            }
        }
    }

    private func scan() {
        guard !scanning else { return }
        scanning = true
        let index = self.index
        let firstScan = !loaded // a warm cache can make the first refresh "unchanged"
        let readOnly = quiet
        queue.async { [weak self] in
            let changed = index.refresh()
            if !readOnly { index.saveCache() }
            let turns: [Turn]? = changed || firstScan ? index.turns : nil
            let names = index.sessionNames
            let covered = index.coveredFrom
            Task { @MainActor in
                guard let self else { return }
                self.scanning = false
                self.coveredFrom = covered
                if let turns { self.turns = turns }
                self.names = names
                if !self.loaded {
                    self.loaded = true
                    if self.notice == Self.loadingNotice { self.notice = nil }
                    // A reading saved before the logs were read has not calibrated anything yet.
                    if let r = self.store.state.lastExact { self.calibrate(from: r, fresh: Self.measured(by: r)) }
                    self.readTap()
                    self.sync(force: false)
                }
                self.recompute()
            }
        }
    }

    private func take(from index: LogIndex) {
        turns = index.turns
        coveredFrom = index.coveredFrom
        names = index.sessionNames
    }

    // MARK: Exact readings

    private func readTap() {
        let mtime = (try? Paths.tap.resourceValues(forKeys: [.contentModificationDateKey]))?
            .contentModificationDate
        guard let mtime, mtime != tapMTime else { return }
        tapMTime = mtime
        guard let reading = TapFile.read() else { return }
        // Not one dated in the future, which `absorb` turns away too.
        if reading.source == "tap", reading.at <= clock().addingTimeInterval(60) { store.state.tapSeen = reading.at }
        absorb(reading)
    }

    /// Runs the probe once a minute while a window is open, whether or not anything was logged here:
    /// use this Mac can't see (cloud sessions, claude.ai, the phone) moves it too, and a probe is a
    /// tiny Haiku turn. With no window open it waits for one to open: a message here, or a window the usage report lists
    /// (opened elsewhere). A probe would open one.
    /// Forced (Sync) runs regardless of timing, and with no 5-hour limit regardless of use too (`mayProbe`).
    /// Either way, never when it would open a window.
    /// A failure waits before trying again: a minute, doubling to half an hour, or five minutes
    /// when only you can fix it (signed out).
    func sync(force: Bool) {
        guard !probing, !quiet else { return }
        let now = clock()
        // Before the first scan there's no telling whether a window is open.
        guard loaded else {
            if force { notice = Self.loadingNotice }
            return
        }
        refreshFable(force: force, now: now)
        guard mayProbe(now, forced: force) else {
            if force { notice = Self.noWindowNotice }
            return
        }
        // A window is open now, so "none is open" from an earlier Sync no longer holds, whatever this
        // probe says, or whether one runs this tick at all.
        if notice == Self.noWindowNotice { notice = nil }
        if !force {
            // A retry time far ahead was set under a clock that has since been put back.
            if let retry = store.state.probeRetryAt, now < retry, retry < now.addingTimeInterval(3600) { return }
            if let last = store.state.lastExact {
                // Timed from the last reading or the last probe, whichever is later: a probe whose
                // answer added nothing would otherwise run again on the next tick. A clock set back
                // since the reading counts as due (a probe from before it doesn't count at all).
                let clockWentBack = last.at > now.addingTimeInterval(60)
                let probed = lastProbe.flatMap { $0 <= now ? $0 : nil }
                let since = clockWentBack ? (probed ?? .distantPast) : max(last.at, probed ?? .distantPast)
                guard now.timeIntervalSince(since) >= Self.probeEvery else { return }
            }
        }
        // Stamped at launch, not when it answers: a turn logged while it runs is after the reading, so
        // the estimate carries it and the next probe is called for by it, rather than it falling
        // between the two.
        let launched = clock()
        lastProbe = launched
        probing = true
        recompute()
        Task {
            let outcome = await probe()
            probing = false
            switch outcome {
            case .reading(var reading):
                // At launch, unless it took so long (the Mac slept) that the answer is of a later moment.
                let answered = clock()
                reading.at = answered.timeIntervalSince(launched) > Self.slowProbe ? answered : launched
                probeFailures = 0
                store.state.probeError = nil
                store.state.probeRetryAt = nil
                absorb(reading)
            case .failed(let reason):
                // A minute at first, doubling to half an hour; a failure only you can fix (signed out,
                // no CLI) waits five minutes: such a probe fails at once and spends nothing, so the
                // wait only limits how often it starts, and you are noticed back soon after you log in.
                // One you fix doesn't count toward the doubling: once you've logged in, an ordinary failure
                // starts again from a minute.
                let needsYou = Probe.needsYou(reason)
                probeFailures = needsYou ? 0 : probeFailures + 1
                let wait = needsYou ? 300 : min(1800, 60 * pow(2, Double(probeFailures - 1)))
                store.state.probeError = reason
                store.state.probeRetryAt = clock().addingTimeInterval(wait)
            }
            store.save()
            recompute()
        }
    }

    /// Reads the separate weekly Fable limit from Claude Code's own usage report. The probe's limits
    /// don't carry it (they did for a week in September, filed as "Weekly · Fable"); `claude -p /usage`
    /// lists it, and being a local command it makes no model request, so it costs nothing and never
    /// opens a window, which is why it isn't behind the probe's window gate: Fable use on claude.ai or
    /// the phone moves it too. Every 5 minutes with Fable in use on this Mac or no window known to be open
    /// (the report's 5-hour line is how a window opened elsewhere is found), every 30 otherwise, at once
    /// when the held reading's week has ended, and on Sync whatever the timing. A failure waits a minute,
    /// doubling to half an hour, and that wait alone says when the next try is.
    private func refreshFable(force: Bool, now: Date) {
        guard !fableRunning else { return }
        if !force {
            if let retry = fableRetryAt, retry <= now.addingTimeInterval(3600) {
                guard now >= retry else { return }
            } else {
                // Timed from the last report read or the last launch, whichever is later; neither if it is
                // ahead of a clock that has since been put back.
                let checked = store.state.fableChecked.flatMap { $0 <= now.addingTimeInterval(60) ? $0 : nil }
                let launched = fableLaunched.flatMap { $0 <= now ? $0 : nil }
                if let since = [checked, launched].compactMap({ $0 }).max() {
                    // The held reading's week has ended and no report has been read since.
                    let lapsed = store.state.fable.map { now >= $0.resetsAt && (checked ?? .distantPast) < $0.resetsAt } ?? false
                    let busy = turns.reversed().prefix { now.timeIntervalSince($0.at) <= Self.burnLookback }.contains { $0.fable }
                    // Idle, the report is how a 5-hour window opened elsewhere is found, so it looks every 5
                    // minutes. With no 5-hour limit there is none to find, and the 15-minute usage read
                    // (`CreditsFeed`) notices the week climbing, so it keeps the quiet half hour: each run is
                    // a `claude` launch, about 3 seconds of CPU.
                    let every = busy ? Self.fableEveryBusy
                        : !noFiveHourLimit && !windowOpen(now) ? Self.reportEveryIdle : Self.fableEveryQuiet
                    guard lapsed || now.timeIntervalSince(since) >= every else { return }
                }
            }
        }
        let launched = clock()
        fableLaunched = launched
        fableRunning = true
        Task {
            let outcome = await usage()
            fableRunning = false
            switch outcome {
            case .limits(let limits):
                fableFailures = 0
                fableRetryAt = nil
                usageAnswered()
                let wasOpen = windowOpen(clock())
                takeFable(limits, at: launched)
                // A window opened away from this Mac: probe now rather than at the next tick.
                if !wasOpen, windowOpen(clock()) {
                    store.save()
                    sync(force: false)
                }
            case .failed:
                fableFailures += 1
                fableRetryAt = clock().addingTimeInterval(min(1800, 60 * pow(2, Double(fableFailures - 1))))
            }
            store.save()
            recompute()
        }
    }

    /// Files the Fable limit from a usage report: the line named Fable, with its reset read from the text.
    /// The Fable week ends with the weekly window, and the report floors the Fable reset to the minute
    /// ("2:59pm" against the all-models week's "3pm", for the same moment), so a reset within a quarter
    /// hour of the weekly window's is that one, and the window's stands in when the text couldn't be read.
    /// A report with no Fable line among its limits is noted as a plan without the limit only when it can't
    /// be a report served from Claude Code's cache, which leaves the per-model limits out: when it lists another
    /// model's limit, when no Fable limit was ever read, or when a day has passed since the last one's week
    /// ended. Otherwise (just after the week rolled over, say) the Fable limit is not known yet rather than
    /// none. A reading still in its week is kept either way, and so is one whose new reset couldn't be placed.
    func takeFable(_ limits: [Probe.UsageLimit], at: Date) {
        store.state.fableChecked = at
        // The 5-hour line's reset, for the probe gate. The report prints it to the minute, floored, so the
        // real reset is that or a little later and the gate's margin still holds. No 5-hour window resets
        // more than five hours out, so a time read as tomorrow's (or a misread one) opens nothing.
        store.state.sessionResets = limits.first { $0.kind == "session" }?.resetsAt
            .flatMap { $0 > at && $0 <= at.addingTimeInterval(Self.fiveHours + 60) ? $0 : nil }
        // The week's line, for the probe gate once there is no 5-hour limit: use elsewhere shows here first.
        store.state.reportWeek = limits.first { $0.kind == "week" && ["week", "all models"].contains($0.name.lowercased()) }
            .flatMap { l in l.resetsAt.map { Window(pct: l.pct, resetsAt: $0, at: at) } }
        guard let fable = limits.first(where: { $0.name.lowercased().contains("fable") }) else {
            let otherModel = limits.contains { $0.kind == "week" && !["week", "all models"].contains($0.name.lowercased()) }
            let hadOne = store.state.fable.map { at.timeIntervalSince($0.resetsAt) < Self.cachedReportsFor } ?? false
            store.state.fableNone = otherModel || !hadOne ? at : nil
            return
        }
        store.state.fableNone = nil
        let held = (store.state.lastExact?.weekly?.resetsAt).flatMap { $0 > at ? $0 : nil }
        var resets = fable.resetsAt
        if let held, resets == nil || Window.same(resets, held) { resets = held }
        guard let resets, resets > at else { return }
        store.state.fable = Window(pct: fable.pct, resetsAt: resets, at: at).normalized
    }

    /// The plan has no 5-hour limit (a verified Ultra account, from Oct 30, 2026): the 5-hour card, its alerts and
    /// windows go, and the week leads the menu bar.
    var noFiveHourLimit: Bool { store.state.fiveHourGoneSince != nil }

    /// What a usage report said about the 5-hour (session) limit. Two reports in a row with the week but no
    /// session limit say it's gone, so one odd report can't silence the 5-hour alerts; the first that lists
    /// one again brings it back, since a card shown for nothing costs less than alerts missed.
    func noteSessionLimit(_ has: Bool?, at: Date) {
        guard let has, at != store.state.sessionReadAt else { return }
        store.state.sessionReadAt = at
        if has {
            store.state.noSessionReads = 0
            store.state.fiveHourGoneSince = nil
        } else {
            store.state.noSessionReads += 1
            if store.state.noSessionReads >= 2, store.state.fiveHourGoneSince == nil {
                store.state.fiveHourGoneSince = at
                // What's held of the last 5-hour window would carry over and draw a card for it.
                store.state.lastExact?.fiveHour = nil
                store.state.sessionResets = nil
            }
        }
        store.save()
    }

    /// The usage report answered. It runs the same Claude Code and needs a sign-in too, so a held probe error
    /// that said Claude Code is signed out, missing or won't start no longer holds. Probes wait for an open
    /// window, so signing in (or installing Claude Code) while idle would otherwise leave the cards and the
    /// footer saying so until the next message: 1.5's footer says "Install it, then press Sync.", and Sync
    /// with no window open runs only this report. An error the next try may get past (offline) stays.
    func usageAnswered() {
        if let error = store.state.probeError, Probe.needsYou(error) {
            store.state.probeError = nil
            store.state.probeRetryAt = nil
        }
    }

    /// Whether a probe may run now. The meter's own (once a minute) only while `windowOpen`. Sync's (`forced`)
    /// too on a plan with a 5-hour limit, where a probe with no window open would open one. With no 5-hour
    /// limit a probe opens nothing, and `windowOpen` there only says whether there is anything new to measure:
    /// that holds the meter's own probes back, not a Sync you pressed (1.5: before, Sync on such a plan with no
    /// use in the last 10 minutes took no reading and said why instead).
    func mayProbe(_ now: Date, forced: Bool) -> Bool {
        windowOpen(now) || (forced && noFiveHourLimit)
    }

    /// A probe is a request, and a request opens a 5-hour window if none is open, moving your
    /// reset. So only probe while a window is known to be open: the last reading's window hasn't
    /// reset (whether or not anything was logged here), the usage report lists a later one (opened
    /// away from this Mac), or a message went out after it did. With no reading to go on, the report's
    /// window or right after a message. Never in the last two minutes of any.
    func windowOpen(_ now: Date) -> Bool {
        // With no 5-hour limit a probe opens nothing, so it only waits for something to measure: use on this
        // Mac or in the cloud in the last 10 minutes, or a usage report showing the week above the last reading.
        if noFiveHourLimit {
            func recent(_ at: Date?) -> Bool { at.map { (0..<600).contains(now.timeIntervalSince($0)) } ?? false }
            if recent(turns.last?.at) || recent(cloudSpend.last?.at) { return true }
            if let listed = store.state.reportWeek, let held = store.state.lastExact?.weekly,
               listed.resetsAt > now, listed.pct >= held.pct + 1 || !Window.same(listed.resetsAt, held.resetsAt) { return true }
            return false
        }
        // Not the last two minutes before any reset, measured or walked: a probe launched then can
        // reach the API after the reset and open the next window.
        func clearOfReset(_ opened: Date) -> Bool {
            now < opened.addingTimeInterval(Self.fiveHours - Self.resetMargin)
        }
        // The window the usage report lists, unless the last reading's is that one or a later one: a
        // report read before an early reset can still list the window it ended.
        let measured = store.state.lastExact?.fiveHour?.resetsAt
        if let listed = store.state.sessionResets, now < listed.addingTimeInterval(-Self.resetMargin),
           measured.map({ listed > $0.addingTimeInterval(Self.resetMargin) }) ?? true { return true }
        // The last reading's window first, with nothing logged here at all (use only elsewhere: cloud
        // sessions, claude.ai) as much as with.
        if let resets = measured {
            // A message after the reset opened a window, but that one ends too.
            if now < resets.addingTimeInterval(-Self.resetMargin) { return true }
            guard let opened = openWindow(after: resets, now: now) else { return false }
            return clearOfReset(opened)
        }
        // The window that message is in may have opened hours before it and be about to end.
        guard let first = turns.first?.at, let latest = turns.last?.at, now.timeIntervalSince(latest) < 600,
              let opened = openWindow(after: first, now: now) else { return false }
        return clearOfReset(opened)
    }

    /// When the 5-hour window open at `now` opened, walking forward from a reset: each window
    /// opens at the first message after the last one closed. Nil when none is open.
    private func openWindow(after anchor: Date, now: Date) -> Date? {
        var anchor = anchor
        while true {
            let i = first(atOrAfter: anchor)
            guard i < turns.count, turns[i].at <= now else { return nil }
            let opened = Self.windowOpening(turns[i].at)
            let end = opened.addingTimeInterval(Self.fiveHours)
            if end > now { return opened }
            anchor = end
        }
    }

    func absorb(_ incoming: ExactReading) {
        let now = clock()
        // A reading dated in the future (a clock ahead, a drop-in in milliseconds) would block
        // every later one.
        guard incoming.at <= now.addingTimeInterval(60) else { return }
        var reading = incoming
        func stamped(_ w: Window) -> Window {
            var n = w.normalized
            n.at = n.at ?? reading.at
            return n
        }
        reading.fiveHour = reading.fiveHour.map(stamped)
        reading.weekly = reading.weekly.map(stamped)
        reading.extras = reading.extras.mapValues(stamped)

        var fresh: Set<String> = []
        var restarted: Set<String> = []
        if let last = store.state.lastExact {
            // Newer than what's held, unless the clock was set back since that was taken. Or a probe's,
            // which is dated when it was launched: a statusline reading taken in while it ran is newer, but
            // the probe measured its windows itself (a drop, an early reset, a Fable bucket the statusline
            // can't carry), so it goes through `pick` window by window rather than being thrown away.
            let probedMeanwhile = reading.source == "probe" && last.source != "probe"
                && last.at.timeIntervalSince(reading.at) <= Self.slowProbe
            guard reading.at > last.at || probedMeanwhile || last.at > now.addingTimeInterval(60) else { return }
            let behind = probedMeanwhile && reading.at <= last.at
            // Windows saved before they carried their own time were measured with their reading.
            func dated(_ w: Window?) -> Window? { w.map { var d = $0; d.at = d.at ?? last.at; return d } }
            var isFresh = false
            // Only the probe measures at its reading's time. Everything from tap.json (the statusline, and
            // Claude Dashboard relaying sessions' statuslines) is stamped when written and can carry an old
            // number: on Oct 12 the dashboard dropped in weekly 50% while the week was at 59%, which read
            // as an early reset and taught a weekly cap of $150.
            let measuredNow = reading.source == "probe"
            (reading.fiveHour, isFresh) = pick(reading.fiveHour, over: dated(last.fiveHour), span: Self.fiveHours,
                                               measuredNow: measuredNow, behind: behind)
            if isFresh { fresh.insert("5h") }
            (reading.weekly, isFresh) = pick(reading.weekly, over: dated(last.weekly), span: Self.week,
                                             measuredNow: measuredNow, behind: behind)
            if isFresh { fresh.insert("week") }
            // A window Anthropic just reset early: the estimate before it couldn't have known (so it
            // isn't scored), and the window's 80% and 95% alerts can go out again.
            if let r = reading.fiveHour?.restartedAt, r != last.fiveHour?.restartedAt {
                restarted.insert("5h")
                rearmAlerts([Self.fiveHourTitle, "pace"], resets: reading.fiveHour!.resetsAt)
            }
            if let r = reading.weekly?.restartedAt, r != last.weekly?.restartedAt {
                restarted.insert("week")
                rearmAlerts([Self.weeklyTitle, Notifier.weekPace], resets: reading.weekly!.resetsAt)
            }
            if noFiveHourLimit {
                reading.fiveHour = nil
                fresh.remove("5h")
            }
            // The tap reports no per-model buckets; keep the last ones known until they reset.
            if reading.extras.isEmpty { reading.extras = last.extras.filter { now < $0.value.resetsAt } }
        } else {
            if noFiveHourLimit { reading.fiveHour = nil }
            if reading.fiveHour != nil { fresh.insert("5h") }
            if reading.weekly != nil { fresh.insert("week") }
        }
        // A per-model bucket for Fable (the probe carried one for a week in September): the newest
        // reading of that limit there is, when this reading measured it itself.
        if let w = reading.extras.first(where: { $0.key.lowercased().contains("fable") })?.value,
           abs((w.at ?? reading.at).timeIntervalSince(reading.at)) < 1 {
            store.state.fable = Window(pct: w.pct, resetsAt: w.resetsAt, at: reading.at)
            store.state.fableChecked = reading.at
        }
        // Nothing new in it (a statusline redrawing old numbers): not a reading.
        guard !fresh.isEmpty else { return }

        recordAccuracy(reading, fresh: fresh.subtracting(restarted))
        calibrate(from: reading, fresh: fresh)
        // The history log is a file in the real support folder, so a read-only store (the replay,
        // a test harness) never adds to it, whatever else it does.
        if noFiveHourLimit { reading.noFiveHourLimit = true }
        if !quiet, !store.readOnly { HistoryLog.append(reading) }
        store.state.lastExact = reading
        store.save()
        recompute()
    }

    /// The windows a reading measured itself, not ones it carried over from an earlier reading.
    static func measured(by r: ExactReading) -> Set<String> {
        var own: Set<String> = []
        if let w = r.fiveHour, abs((w.at ?? r.at).timeIntervalSince(r.at)) < 1 { own.insert("5h") }
        if let w = r.weekly, abs((w.at ?? r.at).timeIntervalSince(r.at)) < 1 { own.insert("week") }
        return own
    }

    /// The newer of two measurements of a window, and whether it's the new one. A window the
    /// new reading lacks carries over while it hasn't reset. `measuredNow`: the number was
    /// measured at the reading's time (a probe), not carried by the statusline or a drop-in. `behind`: a
    /// probe older than the statusline reading held (taken in while it ran), so the window may have climbed
    /// since it measured, and only a fall by tens is Anthropic resetting it.
    private func pick(_ new: Window?, over old: Window?, span: TimeInterval, measuredNow: Bool,
                      behind: Bool = false) -> (Window?, Bool) {
        // A window the new reading lacks is kept, reset or not: still running, or the last known
        // reset to walk on from. (The statusline drops a window the moment it resets.)
        guard var new else { return (old, false) }
        if let old {
            // A window that reset before the one already held is an old number re-sent.
            if new.resetsAt < old.resetsAt.addingTimeInterval(-900) { return (old, false) }
            if Window.same(old.resetsAt, new.resetsAt) {
                // The statusline stamps when it redraws, not when its number was measured, so
                // from it an unchanged number, or a lower one, is an old one again.
                if !measuredNow, new.pct <= old.pct + 0.5 { return (old, false) }
                // And once Anthropic has reset a window early it may redraw numbers from before,
                // higher than the window now is, which would read as a climb; the probe a minute
                // apart has the window instead.
                if !measuredNow, old.restartedAt != nil { return (old, false) }
                // Measured now, a drop of a few points is Anthropic resetting the window's usage
                // before its time; it happened after the last higher measurement. A smaller one is
                // an old number re-sent, unless it fell to nothing from a point or more: a window reset
                // early while it was still small. Otherwise the window keeps any such reset it had.
                let drop = behind ? Self.behindDrop : Self.restartDrop
                let toNothing = measuredNow && !behind && new.pct < 0.5 && old.pct >= 1
                if measuredNow, !toNothing, new.pct < old.pct - 0.5, new.pct >= old.pct - drop { return (old, false) }
                if new.pct < old.pct - drop || toNothing {
                    Self.markRestart(&new, after: old)
                } else {
                    new.restartedAt = old.restartedAt
                    new.restartedLate = old.restartedLate
                }
            } else if new.resetsAt.addingTimeInterval(-span) < old.resetsAt.addingTimeInterval(-60) {
                // A later window that began before the held one was due to reset (a window opens at
                // or after the last one's reset): Anthropic ended that one early. From any source: a
                // later window can't be an old number re-sent, so the statusline seeing it first counts.
                Self.markRestart(&new, after: old)
            }
        }
        return (new, true)
    }

    /// Notes that Anthropic reset a window early, as near as the readings can tell: right after the
    /// last time the old one was measured. If that was long ago (nothing was measuring, so the reset
    /// could be anywhere after it) it is marked late: it still counts from there, which can put a
    /// little of the old window's spend into the new one (only shrinking "Elsewhere"; on Oct 7 the
    /// reset was seen at 04:28 and had happened at 03:24, so counting from when it was seen showed the
    /// week at 0.1% of shares and the old week climbing to 96%), but it can't teach a cap.
    private static func markRestart(_ new: inout Window, after old: Window) {
        let seen = new.at ?? old.at ?? .distantPast
        guard let last = old.at else { // never measured: when it was seen is all there is
            new.restartedAt = seen
            new.restartedLate = true
            return
        }
        // (No later than the reading that saw it: a probe's, dated at its launch, can be older than a
        // statusline reading taken in while it ran.)
        new.restartedAt = min(last, seen)
        new.restartedLate = seen.timeIntervalSince(last) > 1800 ? true : nil
    }

    /// Forgets that a window's alerts went out, so they can again: Anthropic reset its usage early.
    private func rearmAlerts(_ kinds: [String], resets: Date) {
        store.state.notified.removeAll { key in
            let parts = key.split(separator: "|")
            guard parts.count == 3, kinds.contains(String(parts[0])), let epoch = Double(parts[1]) else { return false }
            return Window.same(Date(timeIntervalSince1970: epoch), resets)
        }
    }

    /// How the meter's estimate has held up: what it would have shown for this reading's moment
    /// knowing only a reading 15 to 60 minutes older (the estimate as you see it when readings
    /// stall), against what this reading says. Readings come about once a minute while you work, so
    /// scoring against the previous one would measure almost nothing. At most one check per window
    /// per 15 minutes, so the last twenty cover hours, not minutes. Not a window at the cap (it stops
    /// climbing at 100%) nor one Anthropic reset early in between; and an estimate that had the wrong
    /// window altogether is counted apart (`accuracyUnscored`), not dropped quietly.
    private static let checkLag: ClosedRange<TimeInterval> = 900...3600
    private static let checkEvery: TimeInterval = 900
    /// How many checks are kept (the replay keeps all of its own).
    var checkLimit = 200
    /// Readings that had a check coming but whose estimate had the wrong window.
    private(set) var accuracyUnscored = 0

    private func recordAccuracy(_ reading: ExactReading, fresh: Set<String>) {
        guard loaded else { return }
        let cal = store.state.calibration
        var checks = store.state.checks ?? []
        var history: [ExactReading]?
        for (name, exactWindow, cap) in [("5h", reading.fiveHour, cal.cap5h), ("week", reading.weekly, cal.capWeek)] {
            guard fresh.contains(name), cap != nil, let exact = exactWindow, exact.pct < 99 else { continue }
            // (Not timed from a check dated ahead of the clock: it was set back since, and the spacing
            // would hold every check off until it caught up.)
            if let last = checks.last(where: { $0.window == name }), last.at <= clock().addingTimeInterval(60),
               reading.at.timeIntervalSince(last.at) < Self.checkEvery { continue }
            let readings = history ?? exactHistory(since: reading.at.addingTimeInterval(-Self.checkLag.upperBound))
            history = readings
            guard let anchor = readings.last(where: {
                      Self.checkLag.contains(reading.at.timeIntervalSince($0.at)) && Self.measured(by: $0).contains(name)
                  }),
                  let held = name == "5h" ? anchor.fiveHour : anchor.weekly, held.pct < 99 else { continue }
            if let reset = exact.restartedAt, reset >= (held.at ?? anchor.at) { continue }
            let shown = estimate(from: anchor, at: reading.at)
            guard let est = name == "5h" ? shown.fiveHour : shown.weekly, !est.idle, let resets = est.resetsAt else { continue }
            guard abs(resets.timeIntervalSince(exact.resetsAt)) < (name == "5h" ? 900 : 3600) else {
                accuracyUnscored += 1
                continue
            }
            checks.append(Check(at: reading.at, window: name, estimated: est.pct, exact: exact.pct,
                                minutesSinceExact: reading.at.timeIntervalSince(anchor.at) / 60, anchor: held.pct))
        }
        store.state.checks = Array(checks.suffix(checkLimit))
    }

    /// What the meter would show for `at` if `anchor` were the only reading it had.
    private func estimate(from anchor: ExactReading, at: Date) -> (fiveHour: WindowView?, weekly: WindowView?) {
        let held = store.state.lastExact
        store.state.lastExact = anchor
        defer { store.state.lastExact = held }
        return (fiveHour(at), weekly(at))
    }

    private func setAccuracy(_ v: inout WindowView, window: String) {
        let recent = (store.state.checks ?? []).filter { $0.window == window }.suffix(20)
        guard !recent.isEmpty else { return }
        let errors = recent.map { $0.estimated - $0.exact }
        let typical = errors.map(abs).reduce(0, +) / Double(errors.count)
        let bias = errors.reduce(0, +) / Double(errors.count)
        var text = String(format: "Estimates made 15 to 60 minutes after a reading have been within ±%.1f pts", typical)
        text += " over \(recent.count) check\(recent.count == 1 ? "" : "s")"
        if recent.count >= 3, abs(bias) >= 1 { text += bias > 0 ? ", usually high" : ", usually low" }
        v.accuracy = String(format: "±%.1f", typical)
        v.accuracyDetail = text + "."
    }

    /// Learns each cap from a fresh measurement: logged spend in the window / fraction used.
    private func calibrate(from r: ExactReading, fresh: Set<String>) {
        guard loaded else { return }
        var c = store.state.calibration
        // At most every 15 minutes, and never the same reading twice (a relaunch replays it),
        // unless the last update is in the future: the clock has been set back since.
        if let last = c.updatedAt, last <= clock().addingTimeInterval(60), r.at.timeIntervalSince(last) < 900 { return }
        var changed = false
        if fresh.contains("5h"), let w = r.fiveHour,
           let cap = impliedCap(w, span: Self.fiveHours, at: w.at ?? r.at, minPct: 10, minSpend: 0.5) {
            c.cap5h = blend(c.basis5h == Self.costBasis ? c.cap5h : nil, cap, pct: w.pct)
            c.basis5h = Self.costBasis
            changed = true
        }
        // A first weekly cap (none yet, or an old basis) only from 10%, as the 5-hour's: the blend moves a held cap
        // slowly at low %, so one taken at 5% lingers. From a blank state on Oct 23 it came at 5% ($142 from $7, the
        // week's start spent away from this Mac), still read $170 at 10% while the week's spend implied $225, and the
        // "This week" shares stood above the weekly card for an hour. A held cap still learns from 5%.
        let firstWeek = c.capWeek == nil || c.basisWeek != Self.weekBasis
        if fresh.contains("week"), let w = r.weekly,
           let average = impliedCap(w, span: Self.week, at: w.at ?? r.at, minPct: firstWeek ? 10 : 5, minSpend: 2) {
            // The larger: the average lags a climb that costs more per point, while a day's climb can read low
            // (rounding, use away from this Mac), and a low cap overstates the shares and the estimate both.
            let cap = max(average, recentWeekCap(w, at: w.at ?? r.at) ?? 0)
            c.capWeek = blend(c.basisWeek == Self.weekBasis ? c.capWeek : nil, cap, pct: w.pct)
            c.basisWeek = Self.weekBasis
            changed = true
        }
        if changed {
            c.updatedAt = r.at
            store.state.calibration = c
            store.save()
        }
    }

    /// How far a window's % must fall, measured, to be Anthropic resetting it early (they fall by tens).
    static let restartDrop = 3.0
    /// The same, measured by a probe that a statusline reading overtook while it ran: the window can climb a
    /// few points in that minute or so, but not ten.
    static let behindDrop = 10.0
    /// How long Claude Code can be in use without an exact reading before that's a failure, not a lull.
    static let stalledAfter: TimeInterval = 3600
    /// A window the latest reading is this much newer than its last measurement is `stale`. Ten
    /// minutes: at half an hour the weekly had already climbed from 87% to 95% on spend alone.
    static let staleAfter: TimeInterval = 600
    /// A probe doesn't run this close to a reset: it could reach the API after it and open the next window.
    static let resetMargin: TimeInterval = 120
    /// Longer than this between launching a probe and its answer, the reading is dated at the answer.
    static let slowProbe: TimeInterval = 90

    /// The cap a measurement implies, when it can support one: taken within the last hour and
    /// inside its own window, with the logs reaching back over the window's start (where it began,
    /// if Anthropic reset it early), and a % high enough that whole-percent rounding doesn't
    /// dominate it. Not a window whose early reset was noticed late: the spend since is unknown. Not at the cap: a reading held at 100% while spend goes on (extra usage) would
    /// make the cap look bigger than it is.
    private func impliedCap(_ w: Window, span: TimeInterval, at: Date, minPct: Double, minSpend: Double) -> Double? {
        let now = clock()
        let start = max(w.resetsAt.addingTimeInterval(-span), w.restartedAt ?? .distantPast)
        guard w.pct >= minPct, w.pct < 99, now.timeIntervalSince(at) < 3600, at > start, at < w.resetsAt,
              start >= coveredFrom, w.restartedLate != true else { return nil }
        let spent = spend(from: start, to: at)
        return spent > minSpend ? spent / (w.pct / 100) : nil
    }

    /// The weekly cap from the last day's climb: the spend since this week's reading of a day ago over the points
    /// gained since. The whole week's average lags when a point takes more spend as the week goes on (Oct 28–30: the
    /// average said $2.2–2.7k while the climb said ~$3k, and the estimate ran 14% ahead of the readings). Nil under
    /// 10 points gained (rounding would rule it), or with no reading of this week from then.
    private func recentWeekCap(_ w: Window, at: Date) -> Double? {
        let start = max(w.resetsAt.addingTimeInterval(-Self.week), w.restartedAt ?? .distantPast)
        let from = max(start, at.addingTimeInterval(-86400))
        guard from >= coveredFrom else { return nil }
        guard let past = exactHistory(since: from).first(where: { r in
                  guard let pw = r.weekly, Self.measured(by: r).contains("week") else { return false }
                  return Window.same(pw.resetsAt, w.resetsAt) && pw.restartedAt == w.restartedAt && (pw.at ?? r.at) < at
              }),
              let pw = past.weekly else { return nil }
        let gained = w.pct - pw.pct
        guard gained >= 10 else { return nil }
        let spent = spend(from: pw.at ?? past.at, to: at)
        return spent > 2 ? spent / (gained / 100) : nil
    }

    /// Moves toward the new value, more the higher the % (rounding matters less there), and at
    /// most 1.5x either way in one step: usage the logs can't see (chat, the phone) drags one
    /// window's ratio down, and one such window shouldn't carry into the next.
    private func blend(_ old: Double?, _ new: Double, pct: Double) -> Double {
        guard let old else { return new }
        let weight = 0.4 * min(1, pct / 25)
        let target = min(max(new, old / 1.5), old * 1.5)
        return old * (1 - weight) + target * weight
    }

    // MARK: Snapshot

    func recompute() {
        let now = clock()
        var s = Snapshot()
        s.loaded = loaded
        s.noFiveHourLimit = noFiveHourLimit
        // The cap the meter leans on: the week once the plan has no 5-hour limit.
        s.calibrated = (noFiveHourLimit ? store.state.calibration.capWeek : store.state.calibration.cap5h) != nil
        s.probing = probing
        // Not a sign-out: that has its own notice on top, with the button that fixes it (1.4).
        if let error = store.state.probeError, !Probe.isSignedOut(error) {
            s.probeStatus = Self.probeStatus(error, retryAt: store.state.probeRetryAt, now: now)
            s.probeBlocked = Probe.blocked(error)
        }
        s.tapSeen = store.state.tapSeen.flatMap { now.timeIntervalSince($0) < 6 * 3600 ? $0 : nil } // a live feed only (FooterView)
        s.hasReading = store.state.lastExact != nil
        s.signIn = signInView(now)
        if cloudKnown, let read = cloudReadAt, now.timeIntervalSince(read) > Self.cloudGapAfter { s.cloudGap = read }
        if loaded {
            s.fiveHour = fiveHour(now)
            if var f = s.fiveHour {
                if !f.exact { setAccuracy(&f, window: "5h") }
                series(&f, now: now)
                s.fiveHour = f
            }
            s.weekly = weekly(now)
            if var w = s.weekly, !w.exact {
                setAccuracy(&w, window: "week")
                s.weekly = w
            }
            // Signed out, the probe can't measure, so a card with nothing recent behind it (an idle ~0%
            // most of all) would show a guess that reads like a reading. A Dashboard-fed one still shows.
            // Signed out by the keychain record's word too (1.4), not only once a probe has failed: with no
            // window open no probe runs, and the cards went on showing estimates.
            // The week's card whether or not anything was spent here since its reading (1.5): with under half
            // a point logged it still counted as exact, and showed "40%" and "exact · 2d ago" while the meter
            // couldn't know what the week had moved by elsewhere.
            if s.signIn.phase == .out {
                func old(_ w: WindowView, after: TimeInterval) -> Bool {
                    w.asOf.map { now.timeIntervalSince($0) > after } ?? true
                }
                if let f = s.fiveHour, f.idle || f.stale || old(f, after: Self.staleAfter) { s.fiveHour?.blind = true }
                if let w = s.weekly, old(w, after: 86400) { s.weekly?.blind = true }
            }
            s.extras = extras(now)
            let recent = recentBySession(now)
            s.runaways = runaways(recent)
            // A runaway keeps its ⚠ row in Burning now for its whole 30 minutes, even once it has gone
            // quiet, so the alert always has a row to point to (and isn't listed as going cold too).
            let flagged = Set(s.runaways.map(\.id))
            s.burning = burning(recent, flagged: flagged, cloud: cloudBurning(now))
            s.cooling = cooling(recent, now: now).filter { !flagged.contains($0.id) }
            // Signed out, the cloud isn't being read from that moment, though the list only counts as having
            // stopped answering (`cloudGap`) half an hour later.
            s.burnRate = burnRate(now, cloudGap: s.cloudGap != nil || s.signIn.phase == .out)
            tagSharedNames(&s, recent, now: now)
            fillToday(&s, now: now)
            fillWeekShares(&s, now: now)
            s.weekValue = weekValue(s, now: now)
            s.fable = fable(s, now: now)
            // The Fable limit by the week's rule (1.5): signed out with its reading over a day old, it shows no
            // reading. It read "3%" and "exact · 2d 0h ago" beside a weekly card that said there was none. A
            // reading with no time on it counts as old, as it does for the week.
            if s.signIn.phase == .out, let limit = s.fable?.limit,
               limit.asOf.map({ now.timeIntervalSince($0) > 86400 }) ?? true {
                s.fable?.limit?.blind = true
            }
            s.credits = ConsoleCredits.view(anchor: credits.anchor, read: credits.read, now: now)
            s.planCredits = credits.plan.flatMap { $0.everOn || ($0.balance ?? 0) > 0 ? $0 : nil }
            s.weekSurfaces = PlanCredits.currentSurfaces(credits.plan, now: now)
            s.capWarning = updateWarning(noFiveHourLimit ? s.weekly : s.fiveHour)
            shareWarning(s, now: now)
            // In use for an hour since the last reading (its first message after it an hour old, and one
            // in the last 15 minutes) yet nothing exact, when readings come about once a minute while you
            // work. Not the first message after a break: its reading is a minute away. Counted from when
            // this meter started watching, too: work done while it was quit had no one to probe for it.
            watchingSince = watchingSince ?? now
            if let last = store.state.lastExact?.at, let latest = turns.last?.at, let watching = watchingSince,
               now.timeIntervalSince(latest) < 900,
               case let i = first(atOrAfter: max(last, watching).addingTimeInterval(1)), i < turns.count,
               now.timeIntervalSince(turns[i].at) > Self.stalledAfter {
                s.readingsStoppedSince = last
                s.probeError = store.state.probeError
            }
        }

        // A % the card no longer shows (signed out, `blind`) isn't a current reading, so it gets the "~" an estimate
        // has (1.5): the title read "40% · 3d0h" over a weekly card that said "Signed out, so no reading."
        func titlePct(_ w: WindowView) -> String { (w.exact && !w.blind ? "" : "~") + Fmt.pct(w.pct) }
        if s.noFiveHourLimit, let w = s.weekly {
            // The week alone (2026-10-30): "41% · 3d4h", or "~71% · cap Sun 9:40" when the pace spends it first.
            let pct = titlePct(w)
            if let capAt = s.capWarning {
                // The run-out time says AM or PM (2026-11-04). Today's has no weekday, any other day's has one; "cap" goes
                // first when the title won't fit beside the notch with it ("~99% · cap Wed 10:49 AM" is 24 pt too wide).
                let clock = Calendar.current.isDate(capAt, inSameDayAs: now) ? Fmt.periodClock(capAt) : Fmt.periodDayClock(capAt)
                s.menuTitle = Fmt.fittingTitle(["\(pct) · cap \(clock)", "\(pct) · \(clock)"])
            } else if let r = w.resetsAt {
                s.menuTitle = pct + " · " + Fmt.left(r.timeIntervalSince(now)).replacingOccurrences(of: " ", with: "")
            } else {
                s.menuTitle = pct
            }
            s.menuPct = w.pct
            s.level = max(w.level, s.capWarning != nil ? .warn : .normal)
        } else if let f = s.fiveHour {
            let fivePct = titlePct(f)
            // Candidates, longest first; the run-out time says AM or PM (2026-11-04), and "cap" goes if it won't fit.
            var times: [String] = []
            if let capAt = s.capWarning {
                times = ["cap " + Fmt.periodClock(capAt), Fmt.periodClock(capAt)]
            } else if let r = f.resetsAt {
                times = [Fmt.left(r.timeIntervalSince(now))]
            }
            var title = Fmt.fittingTitle(times.map { fivePct + " · " + $0 } + [fivePct])
            var level = max(f.level, s.capWarning != nil ? .warn : .normal)
            if showWeeklyInTitle, let w = s.weekly {
                // With the week, the 5-hour % is left to the ring, so the title fits beside the notch
                // (2026-10-19): "2h50m wk 41%", and "10:49 AM wk ~100%" for a cap ("cap 10:49 AM wk ~100%" is 14 pt too wide).
                let weekPct = " wk " + titlePct(w)
                title = Fmt.fittingTitle(times.map { $0 + weekPct } + [fivePct + weekPct])
                level = max(level, w.level) // colour only by what the title shows
            }
            s.menuTitle = title
            s.menuPct = f.pct
            s.level = level
        } else if loaded {
            s.menuTitle = Fmt.dollars(s.todayCost) + " today"
        }
        snapshot = s
        guard !quiet else { return }
        notifier.check(s, now: now, post: notificationsOn)
        // Turned on in System Settings since the test said blocked.
        if notice == Self.blockedNotice, notifier.authorized { notice = nil }
    }

    private func cost(from: Date, to: Date) -> Double {
        let a = first(atOrAfter: from), b = first(atOrAfter: to)
        return b > a ? spent[b] - spent[a] : 0
    }

    /// The cloud sessions' spend in [from, to): what the list reported, each rise spread over the span it
    /// happened in (see `CloudSpend.share`).
    private func cloudCost(from: Date, to: Date) -> Double {
        guard !cloudSpend.isEmpty, to > from else { return 0 }
        var total = 0.0
        for e in cloudSpend[cloudIndex(atOrAfter: from)...] { total += e.share(from: from, to: to) }
        return total
    }

    /// Index of the first cloud entry booked at or after `date`. Sorted by `at`, and a span ends at its
    /// `at`: nothing before it reaches into a range that starts at `date`.
    private func cloudIndex(atOrAfter date: Date) -> Int {
        var low = 0, high = cloudSpend.count
        while low < high {
            let mid = (low + high) / 2
            if cloudSpend[mid].at < date { low = mid + 1 } else { high = mid }
        }
        return low
    }

    /// This Mac's turns and the cloud sessions together: all the use the meter can put a price on. The
    /// cap is learned from it, so cloud use no longer shrinks the cap, and estimates move with it.
    private func spend(from: Date, to: Date) -> Double {
        cost(from: from, to: to) + cloudCost(from: from, to: to)
    }

    /// Index of the first turn at or after `date` (binary search over the sorted turns).
    private func first(atOrAfter date: Date) -> Int {
        var low = 0, high = turns.count
        while low < high {
            let mid = (low + high) / 2
            if turns[mid].at < date { low = mid + 1 } else { high = mid }
        }
        return low
    }

    func fiveHour(_ now: Date) -> WindowView? {
        guard !noFiveHourLimit else { return nil }
        let last = store.state.lastExact
        let cap = store.state.calibration.cap5h
        var v: WindowView

        if let last, let w = last.fiveHour, now < w.resetsAt {
            let measured = w.at ?? last.at
            let added = cap.map { spend(from: measured, to: now) / $0 * 100 } ?? 0
            let exact = cap != nil ? added < 0.5 : now.timeIntervalSince(measured) < 300
            v = WindowView(title: Self.fiveHourTitle, pct: w.pct + added, resetsAt: w.resetsAt,
                           exact: exact, asOf: measured)
            v.restartedAt = w.restartedAt
            v.stale = last.at.timeIntervalSince(measured) > Self.staleAfter
        } else if let cap {
            // The window has lapsed; find the one open now, walking from the last known reset.
            guard let opened = openWindow(after: last?.fiveHour?.resetsAt ?? turns.first?.at ?? now, now: now) else {
                return WindowView(title: Self.fiveHourTitle, pct: 0, exact: false, asOf: last?.at, idle: true)
            }
            v = WindowView(title: Self.fiveHourTitle, pct: spend(from: opened, to: now) / cap * 100,
                           resetsAt: opened.addingTimeInterval(Self.fiveHours), exact: false, asOf: last?.at)
            // Nothing has measured this window yet: its % is this Mac's spend (and the cloud sessions') alone,
            // so it raises no alert.
            v.stale = true
        } else {
            // No cap yet to estimate with, but whether any window is open is still known.
            if let resets = last?.fiveHour?.resetsAt, now >= resets, openWindow(after: resets, now: now) == nil {
                return WindowView(title: Self.fiveHourTitle, pct: 0, exact: false, asOf: last?.at, idle: true)
            }
            return nil
        }

        if let cap, let resets = v.resetsAt {
            // 20+ minutes of pace before projecting: a window's first minutes are mostly cache
            // writes and would project a cap that isn't coming. Counted from an early reset, if any:
            // the spend before it no longer counts toward this window.
            project(&v, cap: cap, now: now, windowStart: Self.countsFrom(resets, span: Self.fiveHours, v.restartedAt),
                    lookback: 2700, minLookback: 1200)
        }
        return v
    }

    private func weekly(_ now: Date) -> WindowView? {
        guard let last = store.state.lastExact, let w = last.weekly else { return nil }
        let cap = store.state.calibration.capWeek
        let measured = w.at ?? last.at
        var v: WindowView

        if now < w.resetsAt {
            let added = cap.map { spend(from: measured, to: now) / $0 * 100 } ?? 0
            let exact = cap != nil ? added < 0.5 : now.timeIntervalSince(measured) < 300
            v = WindowView(title: Self.weeklyTitle, pct: w.pct + added, resetsAt: w.resetsAt,
                           exact: exact, asOf: measured)
            v.restartedAt = w.restartedAt
            v.stale = last.at.timeIntervalSince(measured) > Self.staleAfter
        } else {
            // Weekly windows reset on a fixed schedule. With no cap learned yet (a fresh install, or one
            // that has only ever seen the 5-hour window) the logs can't be priced as points, so the card
            // stays up at 0%, estimated, until the next reading, instead of vanishing with its week.
            var resets = w.resetsAt
            while resets <= now { resets.addTimeInterval(Self.week) }
            v = WindowView(title: Self.weeklyTitle,
                           pct: cap.map { spend(from: resets.addingTimeInterval(-Self.week), to: now) / $0 * 100 } ?? 0,
                           resetsAt: resets, exact: false, asOf: measured)
            // Nothing has measured this week yet: if Anthropic reset it early, or the Mac slept across
            // the reset, its % is this Mac's spend (and the cloud sessions') alone, so it raises no alert.
            v.stale = true
        }

        if let cap, let resets = v.resetsAt {
            let start = Self.countsFrom(resets, span: Self.week, v.restartedAt)
            // A week under a day old has one sitting to go on: 5% in four hours "ran out Tue 5:30 AM" and
            // put "cap" in the title. Until it has a day, today's pace (and the cap time and title that
            // ride on it) waits, and the 7-day average speaks alone (`forecast`).
            if now.timeIntervalSince(start) >= Self.youngWeek || v.pct >= 100 {
                project(&v, cap: cap, now: now, windowStart: start, lookback: 86400, minLookback: 7200)
            } else {
                v.projection = "Measuring pace…"
            }
            forecast(&v, cap: cap, now: now, resets: resets)
        }
        return v
    }

    /// How long a week counts before today's pace is trusted to project it.
    static let youngWeek: TimeInterval = 86400

    /// The last 24 hours overstate a workday and understate a weekend, so the weekly card leads
    /// with an average and gives today's pace second. The budget is what's left per day to last
    /// until the reset, set against that average.
    private func forecast(_ v: inout WindowView, cap: Double, now: Date, resets: Date) {
        guard v.pct < 100, let (perDay, label, averageLabel) = averagePerDay(now: now, pct: v.pct, resets: resets,
                                                                              restartedAt: v.restartedAt) else { return }
        let daysLeft = resets.timeIntervalSince(now) / 86400
        let atReset = v.pct + perDay * daysLeft
        v.averagePerDay = perDay
        v.averageAtReset = atReset
        if atReset >= 100, perDay > 0 {
            v.averageRunsOut = now.addingTimeInterval((100 - v.pct) / perDay * 86400)
        }

        let average = v.averageRunsOut.map { "\(label) pace: out \(Fmt.when($0))" }
            ?? "\(label) pace: ~\(Fmt.pct(atReset)) at reset"
        let today = v.capAt.map { "today's: out \(Fmt.when($0))" }
            ?? v.atReset.map { "today's: ~\(Fmt.pct($0))" }
        v.projection = [average, today].compactMap { $0 }.joined(separator: " · ")
        v.projectionWarn = v.averageRunsOut != nil

        let budget = (100 - v.pct) / max(daysLeft, 1.0 / 24)
        v.budget = "Budget ~\(Fmt.rate(budget))%/day to the reset · \(averageLabel) \(Fmt.rate(perDay))%/day"
        v.budgetWarn = perDay > budget
    }

    /// Weekly points used per day, from exact readings only. The logs price each model
    /// differently, and a model change inside the span (Opus 5 to 5.5 on Sep 22) makes a
    /// log-based average unreliable. Uses the history log's increments over the last 7 days
    /// once it covers 3+ days; before that, this week's own average once it is a day old.
    private func averagePerDay(now: Date, pct: Double, resets: Date, restartedAt: Date?) -> (Double, String, String)? {
        // Old numbers re-sent (an earlier week, or a lower % for the same week that Anthropic
        // didn't reset early) say nothing new and would count as resets or climbs that never happened.
        var readings: [(at: Date, window: Window)] = []
        for r in exactHistory(since: now.addingTimeInterval(-Self.week)) {
            guard let w = r.weekly else { continue }
            if let held = readings.last?.window {
                if w.resetsAt < held.resetsAt.addingTimeInterval(-900) { continue }
                if Window.same(held.resetsAt, w.resetsAt), w.pct < held.pct - 0.5, w.restartedAt == nil { continue }
            }
            readings.append((at: w.at ?? r.at, window: w))
        }
        if let first = readings.first, now.timeIntervalSince(first.at) >= 3 * 86400 {
            let cap = store.state.calibration.capWeek
            // What a week used after its last reading, up to its reset: this Mac's logs and the cloud sessions,
            // as the cap that turns them into points is learned from both (1.5; it was this Mac's alone, so a
            // week that ended on cloud work counted for less than it used).
            func tail(_ r: (at: Date, window: Window)) -> Double {
                let logged = cap.map { spend(from: r.at, to: r.window.resetsAt) / $0 * 100 } ?? 0
                return min(logged, max(0, 100 - r.window.pct))
            }
            var used = 0.0
            for (a, b) in zip(readings, readings.dropFirst()) {
                if Window.same(a.window.resetsAt, b.window.resetsAt) {
                    // Lower: reset early in between, and used this much since.
                    used += b.window.pct < a.window.pct - 0.5 ? b.window.pct : max(0, b.window.pct - a.window.pct)
                } else if b.window.resetsAt > a.window.resetsAt {
                    used += tail(a) + b.window.pct // a reset between them
                }
            }
            if let last = readings.last {
                used += Window.same(last.window.resetsAt, resets)
                    ? max(0, pct - last.window.pct) // since the last reading
                    : tail(last) + pct               // a reset since: the old week's end, then this one
            }
            return (used / (now.timeIntervalSince(first.at) / 86400), "7-day", "7-day average")
        }
        // The week's own %, over the time it has counted for: from its start, or from the early reset.
        let from = max(resets.addingTimeInterval(-Self.week), restartedAt ?? .distantPast)
        let elapsed = now.timeIntervalSince(from) / 86400
        return elapsed >= 1 ? (pct / elapsed, "Week's", "this week's average") : nil
    }

    /// The history log, read only as far as it has grown since last time.
    private func exactHistory(since: Date) -> [ExactReading] {
        if let made = historyOverride {
            let now = clock()
            return made.filter { $0.at >= since && $0.at <= now }
        }
        let attributes = try? FileManager.default.attributesOfItem(atPath: Paths.history.path)
        let size = (attributes?[.size] as? NSNumber)?.uint64Value ?? 0
        let file = (attributes?[.systemFileNumber] as? NSNumber)?.uint64Value
        // Compacted or replaced: start over. A compaction writes a new file, so it shows as a new file
        // number even when it shrank by less than was appended since the last read.
        if size < historyEnd || file != historyFile {
            historyReadings = []
            historyEnd = 0
            historyFile = file
        }
        if size > historyEnd {
            let (new, end) = HistoryLog.load(from: historyEnd)
            // Kept in time order, so the range asked for below is found rather than filtered out of
            // every reading on every call. Appended in order nearly always; a clock set back or a
            // drop-in out of order is sorted in.
            let inOrder = (new.first.map { first in historyReadings.last.map { first.at >= $0.at } ?? true } ?? true)
                && zip(new, new.dropFirst()).allSatisfy { $0.at <= $1.at }
            historyReadings += new
            if !inOrder { historyReadings.sort { $0.at < $1.at } }
            historyEnd = end
            let horizon = clock().addingTimeInterval(-Self.logSpan)
            let keep = historyIndex(historyReadings, firstAtOrAfter: horizon)
            if keep > 0 { historyReadings.removeFirst(keep) }
        }
        let low = historyIndex(historyReadings, firstAtOrAfter: since)
        let high = historyIndex(historyReadings, firstAfter: clock())
        return low < high ? Array(historyReadings[low..<high]) : []
    }

    /// Index of the first reading at or after `date` (binary search over readings in time order).
    private func historyIndex(_ readings: [ExactReading], firstAtOrAfter date: Date) -> Int {
        var low = 0, high = readings.count
        while low < high {
            let mid = (low + high) / 2
            if readings[mid].at < date { low = mid + 1 } else { high = mid }
        }
        return low
    }

    /// Index of the first reading after `date`.
    private func historyIndex(_ readings: [ExactReading], firstAfter date: Date) -> Int {
        var low = 0, high = readings.count
        while low < high {
            let mid = (low + high) / 2
            if readings[mid].at <= date { low = mid + 1 } else { high = mid }
        }
        return low
    }

    /// Per-model weekly buckets are only known from exact readings; shown as of then.
    private func extras(_ now: Date) -> [WindowView] {
        guard let last = store.state.lastExact else { return [] }
        return last.extras
            .filter { now < $0.value.resetsAt }
            .sorted { $0.key < $1.key }
            .map { WindowView(title: $0.key, pct: $0.value.pct, resetsAt: $0.value.resetsAt,
                              exact: false, asOf: $0.value.at ?? last.at) }
    }

    /// Where a window's count begins: its start, or the early reset Anthropic started it again from.
    private static func countsFrom(_ resets: Date, span: TimeInterval, _ restartedAt: Date?) -> Date {
        max(resets.addingTimeInterval(-span), restartedAt ?? .distantPast)
    }

    /// Extends recent pace to the reset: either where it lands, or when it hits the cap.
    private func project(_ v: inout WindowView, cap: Double, now: Date, windowStart: Date,
                         lookback: TimeInterval, minLookback: TimeInterval) {
        guard let resets = v.resetsAt else { return }
        if v.pct >= 100 {
            v.projection = "At the cap until \(Fmt.when(resets))"
            v.projectionWarn = true
            return
        }
        let span = min(lookback, now.timeIntervalSince(windowStart))
        guard span >= minLookback else {
            v.projection = "Measuring pace…"
            return
        }
        let perHour = spend(from: now.addingTimeInterval(-span), to: now) / cap * 100 / (span / 3600)
        let atReset = v.pct + perHour * resets.timeIntervalSince(now) / 3600
        v.atReset = atReset
        if atReset >= 100 {
            let capAt = now.addingTimeInterval((100 - v.pct) / perHour * 3600)
            v.capAt = capAt
            v.projection = "At this pace: capped at \(Fmt.when(capAt))"
            v.projectionWarn = true
            v.pace = [PacePoint(at: now, pct: v.pct), PacePoint(at: capAt, pct: 100)]
        } else {
            v.projection = "At this pace: ~\(Fmt.pct(atReset)) by reset"
            v.pace = [PacePoint(at: now, pct: v.pct), PacePoint(at: resets, pct: atReset)]
        }
    }

    /// The window's climb so far. The logs give its shape; the displayed % (which includes
    /// usage the logs never see) gives its height. A window Anthropic reset early climbs from its
    /// restart: the spend before that no longer counts, and is drawn flat at 0.
    private func series(_ v: inout WindowView, now: Date) {
        guard let resets = v.resetsAt, !v.idle else { return }
        let start = resets.addingTimeInterval(-Self.fiveHours)
        // A clock set back can put the window's start after now; there's nothing to draw then.
        guard start <= now else { return }
        let from = min(Self.countsFrom(resets, span: Self.fiveHours, v.restartedAt), now)
        let lower = first(atOrAfter: from)
        let upper = max(lower, first(atOrAfter: now.addingTimeInterval(1)))
        let inWindow = turns[lower..<upper]
        let total = inWindow.reduce(0) { $0 + $1.cost }
        var points = [PacePoint(at: start, pct: 0)]
        if from > start { points.append(PacePoint(at: from, pct: 0)) }
        if total > 0 {
            // One point per 2.5 minutes is plenty for a 5-hour chart.
            var spent = 0.0
            var lastBucket = -1.0
            for t in inWindow {
                spent += t.cost
                let point = PacePoint(at: t.at, pct: spent / total * v.pct)
                let bucket = (t.at.timeIntervalSince(start) / 150).rounded(.down)
                if bucket == lastBucket { points[points.count - 1] = point } else { points.append(point) }
                lastBucket = bucket
            }
        }
        points.append(PacePoint(at: now, pct: v.pct))
        v.start = start
        v.series = points
    }

    /// One session's last hour: what burning, runaways and cooling each need.
    private struct Recent {
        var last15 = 0.0
        var last30 = 0.0
        /// The newest turn of any kind, a subagent's included: when the session last did anything.
        var lastTurn: Turn?
        /// The newest turn of the session's own loop. Its model is the row's (mascot, tooltip), and its context
        /// is what a next message would re-write: a helper on Haiku doesn't make a Fable session a Haiku one.
        /// Nil only when the logs hold no turn of its own loop at all.
        var mainTurn: Turn?
        var hourCache = false
    }

    private func recentBySession(_ now: Date) -> [String: Recent] {
        var recent: [String: Recent] = [:]
        var i = turns.count - 1
        while i >= 0 {
            let t = turns[i]
            let age = now.timeIntervalSince(t.at)
            if age > 3600 { break }
            var r = recent[t.session] ?? Recent()
            if r.lastTurn == nil { r.lastTurn = t }
            if r.mainTurn == nil, !t.sidechain { r.mainTurn = t }
            if age <= Self.burnLookback { r.last15 += t.cost }
            if age <= 1800 { r.last30 += t.cost }
            if t.write1h > 0 { r.hourCache = true }
            recent[t.session] = r
            i -= 1
        }
        // A session whose helpers alone have run for the hour: its own loop's last turn is further back. Only
        // then is the rest of the log walked, and only until each such session's is found.
        var missing = Set(recent.filter { $0.value.mainTurn == nil }.keys)
        while i >= 0, !missing.isEmpty {
            let t = turns[i]
            if !t.sidechain, missing.remove(t.session) != nil { recent[t.session]?.mainTurn = t }
            i -= 1
        }
        return recent
    }

    /// Two sessions under one name (two threads in one folder, say) would read as one session both
    /// burning and going cold, so each such row is tagged with when its session started: a time that
    /// never changes, so the same session keeps the same tag as it moves from one list to the other.
    private func tagSharedNames(_ s: inout Snapshot, _ recent: [String: Recent], now: Date) {
        // Only the rows the dropdown has room for (`SessionsSection`).
        let shown = s.burning.prefix(4).map(\.name) + s.cooling.prefix(3).map(\.name)
        let shared = Set(shown.filter { name in shown.filter { $0 == name }.count > 1 })
        guard !shared.isEmpty else { return }
        if firstTurnAt == nil {
            var firsts: [String: Date] = [:]
            for t in turns where firsts[t.session] == nil { firsts[t.session] = t.at } // sorted, so the first seen is the first
            firstTurnAt = firsts
        }
        let firsts = firstTurnAt ?? [:]
        func started(_ id: String) -> String? {
            guard let first = firsts[id].map({ (at: $0, session: id) }),
                  // Its first turn kept, near the edge of the 8 days the logs hold, may not be its first.
                  first.at > coveredFrom.addingTimeInterval(Self.fiveHours) else { return nil }
            return "started " + Fmt.when(first.at)
        }
        func lastRan(_ id: String) -> String? {
            guard let at = recent[id]?.lastTurn?.at else { return nil }
            let idle = now.timeIntervalSince(at)
            return idle < 90 ? "now" : Fmt.duration(idle)
        }
        func tag(_ id: String, _ name: String) -> String? {
            shared.contains(name) ? started(id) ?? lastRan(id) : nil
        }
        for i in s.burning.indices { s.burning[i].tag = tag(s.burning[i].id, s.burning[i].name) }
        for i in s.cooling.indices { s.cooling[i].tag = tag(s.cooling[i].id, s.cooling[i].name) }
        // Two started in the same minute (or too long ago to know) still read alike: those say when
        // they last ran instead.
        let labels = s.burning.prefix(4).map { "\($0.name)\u{0}\($0.tag ?? "")" }
            + s.cooling.prefix(3).map { "\($0.name)\u{0}\($0.tag ?? "")" }
        func apart(_ id: String, _ name: String, _ tag: String?) -> String? {
            guard let tag, labels.filter({ $0 == "\(name)\u{0}\(tag)" }).count > 1 else { return tag }
            return lastRan(id) ?? tag
        }
        for i in s.burning.indices { s.burning[i].tag = apart(s.burning[i].id, s.burning[i].name, s.burning[i].tag) }
        for i in s.cooling.indices { s.cooling[i].tag = apart(s.cooling[i].id, s.cooling[i].name, s.cooling[i].tag) }
    }

    /// Cloud sessions whose cost rose in the last 15 minutes (1.4), as Burning now rows: a day in project
    /// threads showed nothing burning while the cloud spent $40. The sessions list is read every 5 minutes
    /// and each rise is spread over the time since the read before, so a row shows within about 5 minutes of
    /// the spending and its $/hr is the last 15 minutes' share, as this Mac's rows are. The same $0.50/hr
    /// floor. Remote Control work run on this Mac isn't here: its transcripts already make a row. None with
    /// Cloud sessions off (the ledger is empty), and none while the list isn't answering.
    private func cloudBurning(_ now: Date) -> [Burn] {
        guard !cloudSpend.isEmpty else { return [] }
        let from = now.addingTimeInterval(-Self.burnLookback)
        let cap = noFiveHourLimit ? store.state.calibration.capWeek : store.state.calibration.cap5h
        var bySession: [String: (cost: Double, title: String, model: String?, at: Date)] = [:]
        for e in cloudSpend[cloudIndex(atOrAfter: from)...] {
            let part = e.share(from: from, to: now)
            guard part > 0 else { continue }
            var b = bySession[e.session] ?? (0, e.title, e.model, e.at)
            b.cost += part
            if e.at >= b.at { b = (b.cost, e.title, e.model ?? b.model, e.at) }
            bySession[e.session] = b
        }
        return bySession.compactMap { session, b in
            let perHour = b.cost / (Self.burnLookback / 3600)
            guard perHour >= 0.5 else { return nil }
            return Burn(id: "cloud:" + session, name: b.title, model: b.model.map(Fmt.model) ?? "",
                        perHour: perHour, pctPerHour: cap.map { perHour / $0 * 100 }, cloud: true)
        }
    }

    /// Runaways (`flagged`) first, so the dropdown's four rows always include them; then by spend. This
    /// Mac's sessions and the cloud's (`cloudBurning`) in one list.
    private func burning(_ recent: [String: Recent], flagged: Set<String>, cloud: [Burn] = []) -> [Burn] {
        // %/hr of the 5-hour window, or of the week when there is no 5-hour limit.
        let cap = noFiveHourLimit ? store.state.calibration.capWeek : store.state.calibration.cap5h
        let mac: [Burn] = recent.compactMap { session, r in
            guard r.last15 > 0 || flagged.contains(session), let t = r.lastTurn else { return nil }
            let perHour = r.last15 / (Self.burnLookback / 3600)
            guard perHour >= 0.5 || flagged.contains(session) else { return nil }
            // The session's own model, not a helper's that happened to answer last; the spend is all of it.
            return Burn(id: session, name: names[session] ?? "…", model: Fmt.model((r.mainTurn ?? t).model),
                        perHour: perHour, pctPerHour: cap.map { perHour / $0 * 100 })
        }
        return (mac + cloud).sorted { a, b in
            let (fa, fb) = (flagged.contains(a.id), flagged.contains(b.id))
            return fa != fb ? fa : a.perHour > b.perHour
        }
    }

    /// The burn-rate dial's numbers (1.5): everything this Mac logged and the cloud sessions list booked in
    /// the last 15 minutes, as rates. The dollars are Burning now's own (its rows leave out a session under
    /// $0.50/hr; this doesn't, so the two can differ by cents). Tokens are this Mac's: the list has none.
    private func burnRate(_ now: Date, cloudGap: Bool) -> BurnRate {
        let span = Self.burnLookback
        let from = now.addingTimeInterval(-span)
        let lower = first(atOrAfter: from)
        let upper = max(lower, first(atOrAfter: now.addingTimeInterval(1)))
        var mac = 0.0, tokens = 0
        for t in turns[lower..<upper] {
            mac += t.cost
            tokens += t.tokens
        }
        let cloud = cloudCost(from: from, to: now)
        var r = BurnRate()
        r.perHour = (mac + cloud) / (span / 3600)
        r.cloudPerHour = cloud / (span / 3600)
        r.macTokensPerMinute = Double(tokens) / (span / 60)
        let cap = noFiveHourLimit ? store.state.calibration.capWeek : store.state.calibration.cap5h
        r.pctPerHour = cap.map { r.perHour / $0 * 100 }
        r.peakPerHour = burnPeak(now)
        r.cloud = .state(on: cloudOn, known: cloudKnown, gap: cloudGap)
        return r
    }

    /// The busiest whole quarter-hour (on the clock's quarters) of the last 7 days, or of what the logs cover, as
    /// dollars an hour: the spend this Mac and the cloud sessions made together. The quarter now under way isn't
    /// one of them; `BurnRate` sets it beside this itself.
    private func burnPeak(_ now: Date) -> Double {
        let span = Self.burnLookback
        let quarter = Int((now.timeIntervalSince1970 / span).rounded(.down))
        if let held = heldBurnPeak, held.quarter == quarter, held.covered == coveredFrom { return held.perHour }
        let start = max(now.addingTimeInterval(-Self.week), coveredFrom)
        let firstQuarter = Int((start.timeIntervalSince1970 / span).rounded(.up))
        let count = quarter - firstQuarter
        var best = 0.0
        if count > 0 {
            let t0 = Date(timeIntervalSince1970: Double(firstQuarter) * span)
            let t1 = Date(timeIntervalSince1970: Double(quarter) * span)
            var spent = [Double](repeating: 0, count: count)
            let lower = first(atOrAfter: t0)
            for t in turns[lower..<max(lower, first(atOrAfter: t1))] {
                spent[min(count - 1, max(0, Int(t.at.timeIntervalSince(t0) / span)))] += t.cost
            }
            for e in cloudSpend[cloudIndex(atOrAfter: t0)...] {
                // Each quarter its span touches takes its share (a rise is spread over the time since the read before).
                let lo = max(0, Int(max(min(e.from, e.at), t0).timeIntervalSince(t0) / span))
                let hi = min(count - 1, Int(e.at.timeIntervalSince(t0) / span))
                guard lo <= hi else { continue }
                for q in lo...hi {
                    let a = t0.addingTimeInterval(Double(q) * span)
                    spent[q] += e.share(from: a, to: a.addingTimeInterval(span))
                }
            }
            best = (spent.max() ?? 0) / (span / 3600)
        }
        heldBurnPeak = (quarter, coveredFrom, best)
        return best
    }

    /// On once the pace caps the window at least 10 minutes before it resets; off once the pace
    /// lands under 95% at the reset. In between it holds, so a wobbling pace doesn't flicker,
    /// and while it holds with no cap time the reset itself is when the cap comes.
    private func updateWarning(_ f: WindowView?) -> Date? {
        guard let f, !f.idle, f.pct < 100, let resets = f.resetsAt else {
            warningOn = false
            return nil
        }
        if !Window.same(warningWindow, resets) { warningOn = false }
        warningWindow = resets
        if let capAt = f.capAt {
            if capAt <= resets.addingTimeInterval(-600) { warningOn = true }
            return warningOn ? capAt : nil
        }
        if let atReset = f.atReset, atReset < 95 { warningOn = false }
        return warningOn ? resets : nil
    }

    /// Puts the cap warning just worked out into the state for other tools (`CapWarning`), and writes the
    /// file when it says something the file's copy doesn't: on, off, another window, a cap time five minutes
    /// off, or a copy ten minutes old. Every other save carries the newest one along. A quiet meter (the
    /// replay, `--render`, `--status`) writes nothing; its store is read-only besides.
    private func shareWarning(_ s: Snapshot, now: Date) {
        let shared = CapWarning(window: s.noFiveHourLimit ? .week : .fiveHour, capAt: s.capWarning,
                                resetsAt: (s.noFiveHourLimit ? s.weekly : s.fiveHour)?.resetsAt, at: now)
        store.state.capWarning = shared
        if !quiet, shared.needsWrite(over: store.savedWarning) { store.save() }
    }

    private func runaways(_ recent: [String: Recent]) -> [Runaway] {
        // With no 5-hour limit the week is the measure: the old 5-hour cap stops updating at the switch
        // and drifts, and a fresh install never learns one. 5% of the week in half an hour is about the
        // 20% of a 5-hour window it replaces (Vinnie's caps on Nov 4: $137 against $138).
        if noFiveHourLimit {
            guard let cap = store.state.calibration.capWeek else { return [] }
            return recent.compactMap { session, r in
                let weekPct = r.last30 / cap * 100
                return weekPct >= Self.runawayWeekPct
                    ? Runaway(id: session, name: names[session] ?? "…", pct: weekPct, weekPct: weekPct) : nil
            }
            .sorted { $0.pct > $1.pct }
        }
        guard let cap = store.state.calibration.cap5h else { return [] }
        return recent.compactMap { session, r in
            let pct = r.last30 / cap * 100
            return pct >= Self.runawayPct ? Runaway(id: session, name: names[session] ?? "…", pct: pct) : nil
        }
        .sorted { $0.pct > $1.pct }
    }

    private func cooling(_ recent: [String: Recent], now: Date) -> [Cooling] {
        // Priced against the 5-hour window, or the week when there is none (`Cooling.extraPct`).
        let cap = noFiveHourLimit ? store.state.calibration.capWeek : store.state.calibration.cap5h
        return recent.compactMap { session, r -> Cooling? in
            guard let last = r.lastTurn else { return nil }
            // Quiet for 15 minutes, helpers included: until then it is Burning now's, never both.
            guard now.timeIntervalSince(last.at) >= Self.burnLookback else { return nil }
            // The next message goes to the session's own loop, so that loop's last turn says what is written
            // again (its context, at its model's price) and when (its cache counts from its own last turn; a
            // helper has a context of its own and keeps neither warm). The same turn as `last` unless a helper
            // answered after it.
            let t = r.mainTurn ?? last
            let ttl: TimeInterval = r.hourCache ? 3600 : 300
            let idle = now.timeIntervalSince(t.at)
            guard idle < ttl, let price = Pricing.price(for: t.model) else { return nil }
            // Cold, the whole prompt is written to cache again instead of read from it.
            let context = Double(t.input + t.cacheRead + t.cacheWrite)
            let rate = Pricing.rates(price, promptTokens: Int(context)) // a long prompt can cost more
            let write = rate.input * (ttl == 3600 ? 2 : 1.25)
            let extra = context * (write - rate.cacheRead) / 1_000_000 * (t.fast && price.fast ? 2 : 1)
            guard extra >= 0.5 else { return nil }
            return Cooling(id: session, name: names[session] ?? t.project,
                           coldAt: t.at.addingTimeInterval(ttl), extra: extra,
                           extraPct: cap.map { extra / $0 * 100 }, model: Fmt.model(t.model))
        }
        .sorted { $0.coldAt < $1.coldAt }
    }

    private func fillWeekShares(_ s: inout Snapshot, now: Date) {
        guard let w = s.weekly, let resets = w.resetsAt, let cap = store.state.calibration.capWeek else { return }
        var byProject: [String: Double] = [:]
        // From the week's start, or from the early reset that started its count again.
        let begin = max(resets.addingTimeInterval(-Self.week), w.restartedAt ?? .distantPast)
        for t in turns[first(atOrAfter: begin)...] {
            byProject[t.project, default: 0] += t.cost
        }
        var shares = byProject.map { Share(id: $0.key, pct: $0.value / cap * 100, cost: $0.value) }
        // The cloud sessions by title, at the same cap: exact dollars from the sessions list.
        for (title, dollars) in cloudByTitle(from: begin, to: now) where dollars >= 0.005 {
            shares.append(Share(id: "Cloud: " + title, pct: dollars / cap * 100, cost: dollars, cloud: true))
        }
        s.weekShares = shares.sorted { $0.pct > $1.pct }
        let other = w.pct - s.weekShares.reduce(0) { $0 + $1.pct }
        s.weekElsewhere = other >= 2 ? other : nil
    }

    /// The cloud sessions' spend in [from, to) by title. From the first entry booked at or after `from`, as
    /// `cloudCost`: one booked before it spent nothing in the range, so scanning the whole ledger every tick was waste.
    private func cloudByTitle(from: Date, to: Date) -> [String: Double] {
        var byTitle: [String: Double] = [:]
        for e in cloudSpend[cloudIndex(atOrAfter: from)...] {
            let part = e.share(from: from, to: to)
            if part > 0 { byTitle[e.title, default: 0] += part }
        }
        return byTitle
    }

    /// The week so far at pay-as-you-go prices: this Mac's turns since the week counts from (as the
    /// project shares count), by day and model; the cloud sessions' spend, exact from the sessions list,
    /// by day too; and "Other", the weekly points neither accounts for, in dollars at the weekly cap.
    /// Days are local days from the week's first to the reset's, so a 3 PM reset gives eight, the first
    /// and last partly. Other is not split by day: split by the exact readings, it went negative on real
    /// weeks (use away from this Mac moves the cap).
    private func weekValue(_ s: Snapshot, now: Date) -> WeekValue? {
        guard let w = s.weekly, let resets = w.resetsAt, now < resets else { return nil }
        let begin = min(Self.countsFrom(resets, span: Self.week, w.restartedAt), now)
        var mac = 0.0
        var byModel: [String: Double] = [:]
        var names: [String: String] = [:]
        let a = first(atOrAfter: begin), b = first(atOrAfter: now)
        if b > a {
            for t in turns[a..<b] {
                mac += t.cost
                let name = names[t.model] ?? {
                    let n = Fmt.model(t.model)
                    names[t.model] = n
                    return n
                }()
                byModel[name, default: 0] += t.cost
            }
        }
        var v = WeekValue(begin: begin, resets: resets, mac: mac)
        if cloudKnown {
            v.cloud = cloudCost(from: begin, to: now)
            // By model counts the cloud sessions too (1.4), each rise under the model the list named when it
            // was booked, as Today's models do. It counted this Mac alone, so a week of Fable threads read
            // as a week of whatever ran here. A rise with no model named is in the total, not in this list.
            v.modelsCloud = true
            for e in cloudSpend[cloudIndex(atOrAfter: begin)...] {
                guard let model = e.model, case let part = e.share(from: begin, to: now), part > 0 else { continue }
                let name = names[model] ?? {
                    let n = Fmt.model(model)
                    names[model] = n
                    return n
                }()
                byModel[name, default: 0] += part
            }
        }
        // The weekly points left once this Mac and the cloud sessions are counted (`fillWeekShares`), so
        // Other is the estimate less the cloud's exact part, never below 0.
        if let points = s.weekElsewhere, let cap = store.state.calibration.capWeek {
            v.elsewhere = points * cap / 100
        }
        v.models = byModel.map { Row(id: $0.key, cost: $0.value, tokens: 0) }.sorted { $0.cost > $1.cost }
        let cal = Calendar.current
        var day = cal.startOfDay(for: resets.addingTimeInterval(-Self.week))
        while day < resets, let next = cal.date(byAdding: .day, value: 1, to: day) {
            let from = max(day, begin), to = min(next, now)
            v.days.append(ValueDay(day: day, mac: to > from ? cost(from: from, to: to) : 0,
                                   cloud: to > from && cloudKnown ? cloudCost(from: from, to: to) : 0,
                                   future: day > now, before: next <= begin))
            day = next
        }
        return v
    }

    // MARK: Fable

    /// The Fable card: the separate weekly Fable limit as last read, or that the plan has none, over
    /// this Mac's Fable use as a part of the overall windows. Nil when there is nothing to say: no
    /// limit known for the week and no Fable use on this Mac this week.
    private func fable(_ s: Snapshot, now: Date) -> FableView? {
        var f = FableView()
        if let w = store.state.fable, now < w.resetsAt {
            f.limit = WindowView(title: Self.fableTitle, pct: w.pct, resetsAt: w.resetsAt, exact: true, asOf: w.at)
        } else if let none = store.state.fableNone, none > (store.state.fable?.at ?? .distantPast) {
            // The last report listed limits but no Fable one, and no reading has come since.
            f.noLimit = true
        }
        let cal = store.state.calibration
        // With the sessions list read, cloud sessions on Fable count too (1.3): most Fable use can be in project
        // threads, and this Mac's alone read "<1% of the week ($2.46)" on a day of Fable threads (Nov 19).
        f.cloud = cloudKnown
        f.cloudGap = s.cloudGap != nil
        if let w = s.fiveHour, !w.idle, let resets = w.resetsAt {
            let from = Self.countsFrom(resets, span: Self.fiveHours, w.restartedAt)
            let cost = fableSpend(from: from, to: now).cost + cloudFable(from: from, to: now)
            f.fiveHourCost = cost
            f.fiveHourPts = cal.cap5h.map { cost / $0 * 100 }
        }
        // The week is the weekly window's (from an early reset, if it had one), or the Fable limit's own
        // when there is no weekly reading.
        if let end = s.weekly?.resetsAt ?? store.state.fable?.resetsAt, now < end {
            let from = Self.countsFrom(end, span: Self.week, s.weekly?.restartedAt)
            let spend = fableSpend(from: from, to: now)
            f.weekCloud = cloudFable(from: from, to: now)
            let cost = spend.cost + f.weekCloud
            f.weekCost = cost
            f.weekTokens = spend.tokens
            f.weekPts = cal.capWeek.map { cost / $0 * 100 }
        }
        let dayStart = Calendar.current.startOfDay(for: now)
        f.todayCost = fableSpend(from: dayStart, to: now).cost + cloudFable(from: dayStart, to: now)
        let used = (f.weekCost ?? 0) > 0 || f.todayCost > 0
        return f.limit != nil || used ? f : nil
    }

    /// What cloud sessions on Fable spent in [from, to). Each rise counts under the model the list named when it
    /// was booked (the list says no more), so a thread that changed models keeps its earlier rises under the old one.
    private func cloudFable(from: Date, to: Date) -> Double {
        guard to > from else { return 0 }
        var total = 0.0
        for e in cloudSpend[cloudIndex(atOrAfter: from)...] where e.fable { total += e.share(from: from, to: to) }
        return total
    }

    /// This Mac's Fable turns in a span: their $-equivalent and tokens.
    private func fableSpend(from: Date, to: Date) -> (cost: Double, tokens: Int) {
        var cost = 0.0, tokens = 0
        let a = first(atOrAfter: from), b = first(atOrAfter: to)
        guard b > a else { return (0, 0) }
        for t in turns[a..<b] where t.fable {
            cost += t.cost
            tokens += t.tokens
        }
        return (cost, tokens)
    }

    // MARK: History

    /// The last seven days of 5-hour windows, this week's climb, and how each plan would have
    /// fared. Exact readings where the history log has them, estimates from the logs otherwise.
    func history() -> History {
        let now = clock()
        var h = History()
        h.calibrated = store.state.calibration.cap5h != nil
        h.noFiveHourLimit = noFiveHourLimit
        let since = now.addingTimeInterval(-Self.week)
        let readings = exactHistory(since: since.addingTimeInterval(-Self.fiveHours))
        h.exactSince = readings.first?.at

        // The latest exact reading of each window, keyed by the minute it resets. A reset reported a
        // minute or so apart (two sources, rounding) is the same window, as everywhere else
        // (`Window.same`): it joins the key already there rather than drawing a window of its own.
        // `top` is the highest it was measured at: a window Anthropic reset early under the same reset
        // time still peaked there before the drop.
        func key(_ d: Date) -> Int { Int((d.timeIntervalSince1970 / 60).rounded()) }
        // `restart` is the early reset its latest reading carries, if Anthropic reset it under the same time.
        var latestExact: [Int: (pct: Double, at: Date, top: Double, restart: Date?)] = [:]
        for r in readings {
            guard let w = r.fiveHour else { continue }
            let at = w.at ?? r.at
            let k = key(w.resetsAt)
            let slot = latestExact.keys.first { abs($0 - k) <= 15 } ?? k
            let top = max(latestExact[slot]?.top ?? 0, w.pct)
            if let held = latestExact[slot], held.at >= at {
                latestExact[slot]?.top = top
                continue
            }
            latestExact[slot] = (w.pct, at, top, w.restartedAt)
        }
        let known = latestExact.keys.map { Date(timeIntervalSince1970: Double($0) * 60) }.sorted()
        let knownStarts = known.map { $0.addingTimeInterval(-Self.fiveHours) }
        // Each known window's span: its 5 hours, except that where the next one began before this one
        // was due, Anthropic ended this one early, at the last time it was measured, and the next
        // is counted from there. (A window opens at or after the last one's reset, so overlap is this.)
        var spans: [(reset: Date, start: Date, end: Date)] = []
        for reset in known {
            var start = reset.addingTimeInterval(-Self.fiveHours)
            if var previous = spans.last, start < previous.end.addingTimeInterval(-900) {
                let seen = latestExact[key(previous.reset)]?.at ?? previous.start
                previous.end = min(previous.end, max(previous.start, seen))
                spans[spans.count - 1] = previous
                start = max(start, previous.end)
            }
            spans.append((reset, start, reset))
        }

        if let cap = store.state.calibration.cap5h {
            // How high a window got: its last exact reading plus what was logged after it, as
            // the live estimate works; the logs alone where no reading covers it.
            // `reset` is the reset its readings are filed under, which is later than `end` for a window
            // Anthropic cut short; the spend runs only to `end`, the rest being the next window's.
            // Past its last reading a window is extended at its own rate (its spend up to that reading per
            // point it measured), not today's cap: the cap moves with how much was used off this Mac, and
            // a window from days ago drawn with today's would peak above what its readings say.
            // Its own rate only from as much as calibration would learn a cap from (10% and $0.50 behind
            // it), and only from the spend since an early reset: a few points over a little spend would
            // carry what was logged after it far past the cap. Short of that, today's cap.
            // The spend is this Mac's and the cloud sessions' together (1.5), as the cap is learned from both:
            // from this Mac's alone, a window spent mostly in the cloud with no reading peaked far too low, and
            // one with a reading took its own rate from a sliver of what the reading had measured.
            func peak(_ start: Date, _ end: Date, reset: Date) -> (Double, Bool) {
                if let e = latestExact[key(reset)] {
                    let before = spend(from: max(start, e.restart ?? .distantPast), to: e.at)
                    let own = e.pct >= 10 && before > 0.5 ? before / (e.pct / 100) : cap
                    return (max(e.top, e.pct + spend(from: e.at, to: min(end, now)) / own * 100), true)
                }
                return (spend(from: start, to: min(end, now)) / cap * 100, false)
            }
            var drawn: [Date] = [] // the resets a window has been drawn for
            // Walk the windows forward from the start of the logs, so their edges are the real
            // ones (each opens at the first message after the last closed, rounded down to 10
            // minutes), snapped to the real window where an exact reading pins one down.
            var anchor = turns.first.map { Self.windowOpening($0.at) } ?? since
            // The first turn kept can sit mid-window (the 8-day trim cut off its start), which would shift
            // every window after it. Begin instead at a message after five quiet hours, which certainly
            // opened one, or at a window a reading pins down, if one comes before the week drawn.
            if let first = turns.first?.at, first < since {
                if let i = turns.indices.dropFirst().first(where: {
                    turns[$0].at <= since && turns[$0].at.timeIntervalSince(turns[$0 - 1].at) >= Self.fiveHours
                }) {
                    anchor = Self.windowOpening(turns[i].at)
                } else if let pinned = spans.first(where: { $0.start <= since })?.start {
                    anchor = pinned
                }
            }
            // No windows open once the plan has no 5-hour limit.
            let gone = store.state.fiveHourGoneSince ?? .distantFuture
            while true {
                let i = first(atOrAfter: anchor)
                guard i < turns.count, turns[i].at <= now, Self.windowOpening(turns[i].at) < gone else { break }
                var start = max(Self.windowOpening(turns[i].at), anchor)
                var end = start.addingTimeInterval(Self.fiveHours)
                var reset = end
                if let span = spans.first(where: { $0.start <= start && start < $0.end }) {
                    // Never reach back into the window before; its spend is already counted.
                    start = max(span.start, anchor)
                    end = span.end
                    reset = span.reset
                } else if let next = knownStarts.first(where: { $0 > start && $0 < end }) {
                    end = next // a known window starts inside this one, so this one ended by then
                    reset = next
                }
                drawn.append(reset)
                if end > since {
                    let (height, exact) = peak(start, end, reset: reset)
                    h.windows.append(HistoryWindow(start: start, end: end, peak: height, exact: exact, open: end > now && gone > now))
                }
                anchor = end
            }
            // A window with a reading but nothing logged here (all chat, say) still happened.
            for end in known where end > since && !drawn.contains(where: { Window.same($0, end) }) {
                // Not back over a window already drawn, one an early reset ended inside this one's span.
                var start = spans.first { $0.reset == end }?.start ?? end.addingTimeInterval(-Self.fiveHours)
                if let before = h.windows.map(\.end).filter({ $0 <= end }).max(), before > start { start = before }
                let (height, _) = peak(start, end, reset: end)
                h.windows.append(HistoryWindow(start: start, end: end, peak: height, exact: true, open: end > now))
            }
            h.windows.sort { $0.start < $1.start }
        }

        if let w = weekly(now), let resets = w.resetsAt, let cap = store.state.calibration.capWeek {
            let start = resets.addingTimeInterval(-Self.week)
            h.weekStart = start
            h.weekEnd = resets
            h.weekNow = w.pct
            // Plan decisions ride on the week, so use the average, not one day's pace.
            h.weekAtReset = w.averageAtReset ?? w.atReset
            let hoursLeft = resets.timeIntervalSince(now) / 3600
            if let perDay = w.averagePerDay {
                h.weekRate = perDay / 24
                h.weekRateIsAverage = true
            } else if let atReset = w.atReset, hoursLeft > 0 {
                h.weekRate = (atReset - w.pct) / hoursLeft
            }
            // Hourly climb from what the meter can price (this Mac's logs and, 1.5, the cloud sessions, as the
            // cap is learned from both), scaled to end at the week's actual %. From this Mac's logs alone, a week
            // spent mostly in project threads took its whole shape from the odd turn here. A week Anthropic reset
            // early climbs to the last % measured before the reset (from the spend alone if none was),
            // drops to 0, and climbs again from there.
            let restart = w.restartedAt.flatMap { $0 > start && $0 < now ? $0 : nil }
            let from = restart ?? start
            let logged = spend(from: from, to: now) / cap * 100
            let scale = logged > 0 ? w.pct / logged : 1
            // Nothing spent that the meter can see since then (all of it used elsewhere): a straight climb to
            // the %, not a flat line that jumps at the end.
            func climb(_ t: Date) -> Double {
                guard logged <= 0 else { return spend(from: from, to: t) / cap * 100 * scale }
                let span = now.timeIntervalSince(from)
                return span > 0 ? w.pct * max(0, t.timeIntervalSince(from)) / span : 0
            }
            var preScale = 1.0
            if let restart, let held = exactHistory(since: start).last(where: { $0.at < restart && $0.weekly != nil })?.weekly {
                let loggedBefore = spend(from: start, to: held.at ?? restart) / cap * 100
                if loggedBefore > 0 { preScale = held.pct / loggedBefore }
            }
            var t = start
            while t < now {
                if let restart, t >= restart, h.weekSeries.last.map({ $0.at < restart }) ?? true {
                    h.weekSeries.append(PacePoint(at: restart, pct: spend(from: start, to: restart) / cap * 100 * preScale))
                    h.weekSeries.append(PacePoint(at: restart.addingTimeInterval(1), pct: 0)) // a chart needs distinct times
                }
                let before = restart.map { t < $0 } ?? false
                h.weekSeries.append(PacePoint(at: t, pct: before ? spend(from: start, to: t) / cap * 100 * preScale
                                                               : climb(t)))
                t.addTimeInterval(3600)
            }
            if let restart, h.weekSeries.last.map({ $0.at < restart }) ?? true {
                h.weekSeries.append(PacePoint(at: restart, pct: spend(from: start, to: restart) / cap * 100 * preScale))
                h.weekSeries.append(PacePoint(at: restart.addingTimeInterval(1), pct: 0))
            }
            h.weekSeries.append(PacePoint(at: now, pct: w.pct))
        }

        h.value = snapshot.weekValue
        h.surfaces = snapshot.weekSurfaces

        let peak = h.windows.map(\.peak).max() ?? 0
        // No projection yet: the card says so ("–") rather than passing off the % so far as the % at reset.
        let week = h.weekAtReset
        // Your own plan's windows are measured as they are, Ultra's temporary one before verification too (compared
        // with the others as the 20x it was on Max 20x: Anthropic gives no size). Once there is no 5-hour limit, no
        // windows are measured, so no plan's 5-hour side can be judged.
        let fiveHourBase = plan.fiveHourMultiplier ?? 20
        h.plans = Plan.allCases.map { p in
            let factor = plan.multiplier / p.multiplier
            let fiveFactor: Double? = noFiveHourLimit ? nil : p == plan ? 1 : p.fiveHourMultiplier.map { fiveHourBase / $0 }
            var runsOut: Date?
            let over = (h.weekNow ?? 0) * factor >= 100
            if !over, let used = h.weekNow, let rate = h.weekRate, rate > 0, let end = h.weekEnd {
                let at = now.addingTimeInterval((100 - used * factor) / (rate * factor) * 3600)
                if at < end { runsOut = at }
            }
            return PlanFit(plan: p, current: p == plan,
                           capped: fiveFactor.map { f in h.windows.filter { $0.peak * f >= 100 }.count } ?? 0,
                           peak: fiveFactor.map { peak * $0 }, weekAtReset: week.map { $0 * factor },
                           weekRunsOut: runsOut, weekOver: over,
                           hasFiveHour: p.fiveHourMultiplier != nil || (p == plan && !noFiveHourLimit))
        }
        return h
    }

    private func fillToday(_ s: inout Snapshot, now: Date) {
        let cal = Calendar.current
        let dayStart = cal.startOfDay(for: now)
        var projects: [String: (Double, Int)] = [:]
        var models: [String: (Double, Int)] = [:]
        var uncached = 0, read = 0, written = 0

        var names: [String: String] = [:]
        for t in turns[first(atOrAfter: dayStart)...] {
            s.todayCost += t.cost
            s.todayTokens += t.tokens
            projects[t.project, default: (0, 0)].0 += t.cost
            projects[t.project, default: (0, 0)].1 += t.tokens
            let name = names[t.model] ?? {
                let n = Fmt.model(t.model)
                names[t.model] = n
                return n
            }()
            models[name, default: (0, 0)].0 += t.cost
            models[name, default: (0, 0)].1 += t.tokens
            uncached += t.input
            read += t.cacheRead
            written += t.cacheWrite
        }
        let prompt = uncached + read + written
        s.cacheHit = prompt > 0 ? Double(read) / Double(prompt) : nil
        // The cloud sessions' part of today (1.3), exact from the sessions list: in the total, as "Cloud: title"
        // rows the way This week lists them, and by model. Before, Today counted this Mac alone, so a day spent
        // in project threads read as a few dollars (Nov 19: $3.10 beside $52 of cloud sessions). Nothing with
        // Cloud sessions off: the ledger is empty then.
        var cloudRows: [String: Double] = [:]
        for e in cloudSpend[cloudIndex(atOrAfter: dayStart)...] {
            let part = e.share(from: dayStart, to: now)
            guard part > 0 else { continue }
            s.todayCloud += part
            cloudRows[e.title, default: 0] += part
            guard let model = e.model else { continue }
            let name = names[model] ?? {
                let n = Fmt.model(model)
                names[model] = n
                return n
            }()
            models[name, default: (0, 0)].0 += part
        }
        s.todayCost += s.todayCloud
        s.projects = (projects.map { Row(id: $0.key, cost: $0.value.0, tokens: $0.value.1) }
            + cloudRows.filter { $0.value >= 0.005 }.map { Row(id: "Cloud: " + $0.key, cost: $0.value, tokens: 0, cloud: true) })
            .sorted { $0.cost > $1.cost }
        s.models = models.map { Row(id: $0.key, cost: $0.value.0, tokens: $0.value.1) }
            .sorted { $0.cost > $1.cost }
        s.daily = (0..<7).reversed().compactMap { back in
            guard let day = cal.date(byAdding: .day, value: -back, to: dayStart),
                  let next = cal.date(byAdding: .day, value: 1, to: day) else { return nil }
            let cloud = cloudCost(from: day, to: min(next, now))
            return DayBar(day: day, cost: cost(from: day, to: next) + cloud, cloud: cloud)
        }
    }

    // MARK: Settings

    func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = nil
        } catch {
            // Plain words first; macOS's own ("The operation couldn't be completed…") after, for looking up.
            loginError = "Couldn't turn \(on ? "on" : "off") Open at login. Try again, or \(on ? "add" : "remove") Claude Meter "
                + "in System Settings → General → Login Items. (macOS said: \(error.localizedDescription))"
        }
        if on, SMAppService.mainApp.status == .requiresApproval {
            loginError = Self.loginApprovalNotice
            SMAppService.openSystemSettingsLoginItems()
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }
}
