import Foundation
@preconcurrency import UserNotifications

/// Posts once per window per threshold (the 5-hour window, the week and the Fable limit), once when the pace
/// is half an hour from a cap, and once when a hot 5-hour window resets.
@MainActor
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    private let store: StateStore
    private let center: UNUserNotificationCenter?
    private let thresholds: [Double] = [80, 95]
    /// Alert kinds (the first part of a sent alert's key) that the meter and the replay name too: the weekly
    /// cap warning with no 5-hour limit, and the Fable limit's thresholds. Neither is a card's title, so the
    /// replay's "backed by a reading" check of the 5-hour and weekly thresholds leaves them alone.
    nonisolated static let weekPace = "pace-week"
    nonisolated static let fable = "fable"
    /// Claude Code's sign-in (1.4): "signin|<its end>|soon" three days before the first day it can end,
    /// "…|anyday" on that day, and "signin|<when>|out" once signed out (once per sign-out: `signedOutTold`).
    nonisolated static let signIn = "signin"
    /// A click on one of those opens the dropdown, where the "Sign in again" button is.
    var onSignInClick: (@MainActor () -> Void)?
    private var currentReset: Date?
    private var peak = 0.0
    /// The restart the peak was last set for: Anthropic resetting a window's usage early starts it again.
    private var restartSeen: Date?
    /// Whether macOS lets this app notify, refreshed once a minute. Nothing is posted, or
    /// counted as sent, until it does, so an alert due while the permission prompt is still
    /// up goes out once it's answered.
    private(set) var authorized = false
    /// Uptime, not the wall clock: a clock set back would hold the next look off until it caught up.
    private var authorizationCheckedAt = -TimeInterval.infinity
    /// Alerts handed to macOS but not yet confirmed, so the next tick doesn't send them again.
    private var pending: Set<String> = []
    /// For the replay test: each alert's key goes here instead of to macOS.
    private let sink: ((String) -> Void)?

    init(store: StateStore, sink: ((String) -> Void)? = nil) {
        self.store = store
        self.sink = sink
        // UNUserNotificationCenter traps outside an app bundle (e.g. `swift run`).
        center = sink != nil || Bundle.main.bundleIdentifier == nil ? nil : UNUserNotificationCenter.current()
        super.init()
        center?.delegate = self
        center?.requestAuthorization(options: [.alert, .sound]) { [weak self] _, _ in
            Task { @MainActor in self?.refreshAuthorization(force: true) }
        }
    }

    /// Without this, macOS drops alerts that arrive while the app is frontmost: whenever the
    /// dropdown or the History window has the focus.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler:
                                            @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }

    /// A click on a banner: the sign-in ones open the dropdown at their button. The rest do as before (nothing).
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        let kind = response.notification.request.content.userInfo["kind"] as? String
        if kind == Self.signIn {
            Task { @MainActor in self.onSignInClick?() }
        }
        completionHandler()
    }

    nonisolated private static func allows(_ status: UNAuthorizationStatus) -> Bool {
        status == .authorized || status == .provisional
    }

    private func refreshAuthorization(force: Bool = false) {
        let uptime = ProcessInfo.processInfo.systemUptime
        guard let center, force || uptime - authorizationCheckedAt > 60 else { return }
        authorizationCheckedAt = uptime
        center.getNotificationSettings { [weak self] settings in
            let allowed = Self.allows(settings.authorizationStatus)
            Task { @MainActor in self?.authorized = allowed }
        }
    }

    /// Follows the 5-hour window every time, so switching alerts back on doesn't announce a
    /// reset from hours ago; posts only when `post` (the Notifications setting) is on.
    func check(_ s: Snapshot, now: Date, post: Bool) {
        guard center != nil || sink != nil, s.loaded else { return }
        refreshAuthorization()
        let send = post && (authorized || sink != nil)

        // A new window, or none open (it lapsed while you were away): announce the reset of
        // one that ran hot either way.
        let resets = s.fiveHour?.resetsAt
        if !Window.same(resets, currentReset) {
            // Also when Anthropic ended it early (the new window carries a restart): `now` is before the
            // reset it was due to.
            let early = s.fiveHour?.restartedAt != nil
            if post, !s.noFiveHourLimit, let previous = currentReset, now >= previous || early, peak >= thresholds[0] {
                announceReset("reset|\(Int(previous.timeIntervalSince1970))|0", send: send, now: now)
            }
            currentReset = resets
            peak = s.fiveHour?.pct ?? 0
            restartSeen = s.fiveHour?.restartedAt
        } else if let f = s.fiveHour {
            if f.restartedAt != restartSeen {
                restartSeen = f.restartedAt
                // The same window used up again from here: the hot one it was is over.
                if post, let restart = f.restartedAt, peak >= thresholds[0] {
                    announceReset("reset|\(Int(restart.timeIntervalSince1970))|0", send: send, now: now)
                }
                peak = f.pct
            } else {
                peak = max(peak, f.pct)
            }
        }
        guard send else { return }
        // A reset that came while macOS wasn't letting this app notify yet (the permission prompt still
        // up): said once it is, if that's within the hour, rather than dropped.
        if let held = heldReset {
            heldReset = nil
            if now.timeIntervalSince(held.at) < 3600 { announceReset(held.key, send: true, now: now) }
        }

        // Not a window nothing has measured for a while: if Anthropic reset it in between, its % is a
        // number only this Mac's spend made up (a false "weekly at 95%" went out that way on Oct 7).
        // A window lapsed since its last reading counts as stale too: nothing has measured the one open now.
        // The banner names the limit in plain words; the card's own title ("Weekly · all models") made
        // "Claude weekly · all models at 80%" (1.4). The alert's key is still the card's title, as saved.
        for (window, name) in [(s.fiveHour, "5-hour window"), (s.weekly, "weekly limit")] {
            guard let w = window, !w.idle, !w.stale, let resets = w.resetsAt else { continue }
            // By the whole percent shown, so a card reading "80%" has had its 80% alert. Crossing both at
            // once (a jump between readings) says so in one banner: the lower is recorded without its own.
            let due = thresholds.filter { w.pct.rounded() >= $0 }
            for t in due {
                once(w.title, resets, "\(Int(t))", now: now,
                     title: "Claude \(name) at \(Fmt.pct(w.pct))",
                     body: "Resets \(Fmt.when(resets)), in \(Fmt.left(resets.timeIntervalSince(now))).",
                     silent: t != due.last)
            }
        }

        // When the current pace (not a held warning) says the cap is half an hour out or less.
        if let f = s.fiveHour, !f.stale, let capAt = f.capAt, s.capWarning != nil, let resets = f.resetsAt {
            let lead = capAt.timeIntervalSince(now)
            if lead > 0, lead <= 1800 {
                once("pace", resets, "0", now: now,
                     title: "Claude 5-hour cap in ~\(Fmt.left(lead))",
                     body: "At this pace you hit it at \(Fmt.when(capAt)). The window resets \(Fmt.when(resets)).")
            }
        }

        // With no 5-hour limit the week is the limit that runs out, so it gets the same warning: once per week
        // (`Meter.absorb` re-arms it after an early reset). The cap time is the last day's pace, held for a
        // week under a day old (`Meter.youngWeek`), so one sitting can't raise it.
        if s.noFiveHourLimit, let w = s.weekly, !w.stale, let capAt = w.capAt, s.capWarning != nil, let resets = w.resetsAt {
            let lead = capAt.timeIntervalSince(now)
            if lead > 0, lead <= 1800 {
                once(Self.weekPace, resets, "0", now: now,
                     title: "Claude weekly cap in ~\(Fmt.left(lead))",
                     body: "At this pace you hit it at \(Fmt.when(capAt)). The week resets \(Fmt.when(resets)).")
            }
        }

        // The separate Fable limit, at the same thresholds. `FableView.limit` is the last real reading of it
        // while its week is open: never an estimate, and nil once that week has reset or the plan has no
        // Fable limit, so neither can raise one.
        if let w = s.fable?.limit, let resets = w.resetsAt {
            let due = thresholds.filter { w.pct.rounded() >= $0 }
            for t in due {
                once(Self.fable, resets, "\(Int(t))", now: now,
                     title: "Claude Fable limit at \(Fmt.pct(w.pct))",
                     body: "Resets \(Fmt.when(resets)), in \(Fmt.left(resets.timeIntervalSince(now))). "
                         + "Fable stops when this fills; other models keep going.",
                     silent: t != due.last)
            }
        }

        // Claude Code's sign-in (1.4). Anthropic ends one about a month after it is made, and when it did on
        // Nov 24 nothing said so for 16 days. Said ahead of time, twice (three days before the first day it
        // can end, and on that day), and once when it has ended; each says where the button is.
        let signIn = s.signIn
        switch signIn.phase {
        case .soon, .anyDay:
            if let ends = signIn.ends, let first = signIn.firstEnd {
                if signIn.phase == .anyDay {
                    // Counts as the earlier one too: a meter first opened this late says it once, not twice.
                    once(Self.signIn, ends, "soon", now: now, title: "", body: "", silent: true)
                    once(Self.signIn, ends, "anyday", now: now,
                         title: "Claude Code's sign-in can end any day now",
                         body: "By \(Fmt.when(ends)) at the latest. Click to open Claude Meter and press Sign in again.",
                         kind: Self.signIn)
                } else {
                    once(Self.signIn, ends, "soon", now: now,
                         title: "Claude Code's sign-in ends soon",
                         body: "Between \(Fmt.day(first)) and \(Fmt.day(ends)). Click to open Claude Meter and press Sign in again.",
                         kind: Self.signIn)
                }
            }
        case .out:
            if store.state.signedOutTold == nil, !pending.contains(Self.signIn) {
                pending.insert(Self.signIn)
                let key = "\(Self.signIn)|\(Int((signIn.since ?? now).timeIntervalSince1970))|out"
                deliver(key: key, title: "Claude Code is signed out",
                        body: "Claude Meter can't read your weekly %, Fable limit or cloud sessions until you sign in. "
                            + "Click to open it and press Sign in again.",
                        kind: Self.signIn) { [weak self] ok in
                    guard let self else { return }
                    self.pending.remove(Self.signIn)
                    guard ok else { return }
                    self.store.state.signedOutTold = now
                    self.store.save()
                }
            }
        case .fine:
            break
        }

        // Exact readings stopped while you work: once per last reading, so a new reading re-arms it. Not while
        // signed out: the sign-in notice above already says why, and what to do.
        if let since = s.readingsStoppedSince, signIn.phase != .out {
            once("stalled", since, "0", now: now,
                 title: "Claude Meter stopped getting exact readings",
                 body: Self.stalledBody(since: since, probeError: s.probeError))
        }

        // A session eating the window fast enough to look like a loop: once per session per window.
        // With no 5-hour limit, once per session per week.
        if let resets = s.fiveHour?.resetsAt ?? (s.noFiveHourLimit ? s.weekly?.resetsAt : nil) {
            for r in s.runaways {
                once("runaway:\(r.id)", resets, "0", now: now,
                     title: "\(r.name) is burning fast",
                     body: "It used \(r.share.replacingOccurrences(of: "of the", with: "of your")) in the last 30 minutes.")
            }
        }
    }

    /// The stalled-readings alert's words. A failed probe is said as the footer says it (`Probe.plain`, 1.5), not
    /// in the probe's own text ("The probe says: Claude Code CLI not found."). Where those words already say
    /// what to do (Claude Code missing, or not starting), the "Try Sync" advice isn't added on top.
    nonisolated static func stalledBody(since: Date, probeError: String?) -> String {
        var parts = ["None since \(Fmt.when(since)), so it's estimating."]
        if let error = probeError {
            // Claude Code's own words can end in a line break (CRLF output): the full stop goes after the words.
            let said = Probe.plain(error, lead: "").trimmingCharacters(in: .whitespacesAndNewlines)
            parts.append(said.last.map { ".!?".contains($0) } == true ? said : said + ".")
        }
        if !(probeError.map(Probe.needsYou) ?? false) {
            parts.append("Try Sync; if that fails too, a Claude Code update may have changed what it reads.")
        }
        return parts.joined(separator: " ")
    }

    /// Sends an alert unless it already went out for this window (allowing for the seconds to
    /// minutes a window's reset time varies by between readings), and records it as sent only
    /// once macOS has taken it.
    /// `silent`: recorded as sent without a banner of its own (another one this tick covers it).
    private func once(_ kind: String, _ resets: Date, _ detail: String, now: Date, title: String, body: String,
                      silent: Bool = false, kind clickKind: String? = nil) {
        let key = "\(kind)|\(Int(resets.timeIntervalSince1970))|\(detail)"
        let sent = store.state.notified.contains { stored in
            let parts = stored.split(separator: "|")
            guard parts.count == 3, parts[0] == kind, parts[2] == detail, let epoch = Double(parts[1]) else { return false }
            return Window.same(Date(timeIntervalSince1970: epoch), resets)
        }
        guard !sent, !pending.contains(key) else { return }
        pending.insert(key)
        deliver(key: key, title: title, body: body, silent: silent, kind: clickKind) { [weak self] ok in
            guard let self else { return }
            self.pending.remove(key)
            guard ok else { return }
            self.store.pruneNotified(now: now) // the app runs for weeks; keys for old windows go as new ones come
            self.store.state.notified.append(key)
            self.store.save()
        }
    }

    /// Posts a sample alert, asking for permission first if it was never asked, and reports
    /// whether the system lets this app notify.
    func test(_ done: @escaping @MainActor (Bool) -> Void) {
        guard let center else { return done(false) }
        center.getNotificationSettings { settings in
            let status = settings.authorizationStatus
            // Asked from this callback, not from inside the Task: the completion-handler form there drew a
            // "consider using asynchronous alternative" warning on every build (1.4).
            if status == .notDetermined {
                center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
                    Task { @MainActor in self.finishTest(granted, done) }
                }
            } else {
                Task { @MainActor in self.finishTest(Self.allows(status), done) }
            }
        }
    }

    private func finishTest(_ allowed: Bool, _ done: @MainActor (Bool) -> Void) {
        authorized = allowed
        authorizationCheckedAt = ProcessInfo.processInfo.systemUptime
        if allowed { deliver(key: "test", title: "Claude Meter", body: "Notifications are working. You'll hear from it at 80% and 95%.") }
        done(allowed)
    }

    private var heldReset: (key: String, at: Date)?

    private func announceReset(_ key: String, send: Bool, now: Date) {
        guard send else { return heldReset = (key, now) }
        deliver(key: key, title: "Claude 5-hour window reset", body: "You're back to a full window.")
    }

    /// `kind`: carried on the banner, so a click on it can be told apart (`didReceive`).
    private func deliver(key: String, title: String, body: String, silent: Bool = false, kind: String? = nil,
                         done: (@MainActor (Bool) -> Void)? = nil) {
        if let sink {
            sink(key)
            done?(true)
            return
        }
        if silent { done?(true); return }
        guard let center else { done?(false); return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        if let kind { content.userInfo = ["kind": kind] }
        center.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)) { error in
            Task { @MainActor in done?(error == nil) }
        }
    }
}
