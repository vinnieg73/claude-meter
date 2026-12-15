import AppKit
import SwiftUI

// Claude Code's sign-in, as far as the meter is concerned (1.4, asked for 2026-12-09).
//
// Anthropic ends a claude.ai sign-in at a fixed date about a month after it is made, however much it is used.
// When that happened on Nov 24, 2026 nothing said so: the probe, the usage report and the cloud sessions
// list all stopped, and for 16 days the dropdown showed this Mac's few dollars as if they were everything.
// So the meter now reads when the sign-in ends (the keychain record's dates, `Credentials.status`), says so
// ahead of time and when it has ended, and has a "Sign in again" button that runs Claude Code's own
// `claude auth login`. The meter never refreshes, stores or shows the token: Claude Code owns the sign-in,
// and the time limit is Anthropic's rule, which this does not get around.

/// The sign-in as the keychain record last described it, kept in state.json so `--status` and a relaunch know
/// it before the keychain answers again. Dates and a reason: no token.
struct SignInRecord: Codable, Equatable {
    var signedIn: Bool
    /// When Anthropic ends this sign-in for good.
    var ends: Date?
    /// Why Claude Code cleared it ("time_limit"), when it says.
    var ended: String?
    var checkedAt: Date
    /// Signed out: since when. The sign-in's own end when the record still has it, else when the meter first saw it gone.
    var outSince: Date?
}

/// A sign-in started from a "Sign in again" button.
enum SignInRun: Equatable {
    case idle
    case waiting(since: Date)
    case done(at: Date)
    case failed(reason: String, at: Date)
}

/// What the dropdown, History and `--status` say about the sign-in.
struct SignInView: Equatable {
    enum Phase: Equatable {
        /// Signed in, with its end more than six days out (or not known).
        case fine
        /// Three days or less before the first day it can end.
        case soon
        /// It can end any day now: Claude Code's own "ends between" has begun.
        case anyDay
        /// Signed out: nothing that needs the sign-in is being read.
        case out
    }

    var phase = Phase.fine
    /// When the sign-in stops for good, while signed in and known.
    var ends: Date?
    /// Signed out: since when, if known.
    var since: Date?
    var run = SignInRun.idle
    /// Cloud sessions is on, so a sign-out stops the cloud sessions list too.
    var cloudOn = true

    /// Claude Code says a sign-in "ends between" three days before its last moment and that moment.
    static let window: TimeInterval = 3 * 86400
    /// How long before the first day it can end the meter starts saying so.
    static let ahead: TimeInterval = 3 * 86400
    /// What signs in again, shown wherever the meter says to.
    static let command = "claude auth login"

    static func phase(ends: Date, now: Date) -> Phase {
        let first = ends.addingTimeInterval(-window)
        if now >= ends { return .out }
        if now >= first { return .anyDay }
        return now >= first.addingTimeInterval(-ahead) ? .soon : .fine
    }

    /// From the keychain record and the probe's own word: signed out when the record says so or its end has
    /// passed, or (the record saying nothing against it) when the probe failed signed out.
    static func make(record: SignInRecord?, probeSignedOut: Bool, now: Date) -> SignInView {
        var v = SignInView()
        let keyOut = record.map { !$0.signedIn || ($0.ends.map { $0 <= now } ?? false) } ?? false
        if keyOut || probeSignedOut {
            v.phase = .out
            v.since = keyOut ? record?.outSince ?? record?.ends : nil
        } else if let ends = record?.ends {
            v.ends = ends
            v.phase = phase(ends: ends, now: now)
        }
        return v
    }

    /// The first day it can end.
    var firstEnd: Date? { ends.map { $0.addingTimeInterval(-Self.window) } }

    /// Whether there is anything to say: a warning, a sign-out, or a sign-in under way or just finished.
    var visible: Bool { phase != .fine || run != .idle }

    /// Red: only for the plain signed-out notice.
    var alarm: Bool { phase == .out && run == .idle }

    enum Action: Equatable { case none, start, cancel, retry }

    var action: Action {
        switch run {
        case .waiting: return .cancel
        case .failed: return .retry
        case .done: return phase == .out ? .start : .none
        case .idle: return phase == .fine ? .none : .start
        }
    }

    var title: String {
        switch run {
        case .waiting: return "Waiting for you to finish in the browser…"
        case .failed: return "Sign-in didn't finish: try again"
        case .done where phase != .out: return ends.map { "Signed in, ends \(Self.short($0))" } ?? "Signed in"
        case .done, .idle: break
        }
        switch phase {
        case .out: return "Claude Code is signed out"
        case .anyDay: return "Sign-in can end any day now"
        case .soon:
            guard let ends, let first = firstEnd else { return "Sign-in ends soon" }
            return "Sign-in ends between \(Fmt.day(first)) and \(Fmt.day(ends))"
        case .fine: return ""
        }
    }

    var detail: String {
        switch run {
        case .waiting:
            return "Claude Code's sign-in page opened in your browser. This gives up after 5 minutes."
        case .failed(let reason, _):
            return (phase == .out ? "Still signed out. " : "") + "\(reason) Try again, or run \(Self.command) in Terminal."
        case .done where phase != .out:
            let from = firstEnd.map { " It can end any day from \(Fmt.day($0)); you'll be told ahead of time." } ?? ""
            return "Reading everything again now." + from
        case .done, .idle: break
        }
        switch phase {
        case .out:
            let since = since.map { "Since \(Fmt.when($0)). " } ?? ""
            let stopped = cloudOn
                ? "Not being read: the weekly %, the Fable limit and cloud sessions, so dollars are this Mac's only."
                : "Not being read: the weekly % and the Fable limit."
            return since + stopped + " Sign in again, or run \(Self.command) in Terminal."
        case .anyDay:
            let by = ends.map { "By \(Fmt.when($0)) at the latest. " } ?? ""
            return by + "The meter stops reading when it ends. Sign in again for a fresh one."
        case .soon:
            return "Anthropic ends each sign-in after about a month. Sign in again any time for a fresh one."
        case .fine: return ""
        }
    }

    /// One line for `--status`.
    var statusLine: String {
        switch phase {
        case .out: return "signed out" + (since.map { " since \(Fmt.when($0))" } ?? "") + "; run \(Self.command)"
        case .fine, .soon, .anyDay:
            guard let ends, let first = firstEnd else { return "signed in, end not known" }
            let words = phase == .anyDay ? "can end any day now, by \(Fmt.when(ends))" : "ends between \(Fmt.day(first)) and \(Fmt.day(ends)) (by \(Fmt.when(ends)))"
            return "signed in, \(words)"
        }
    }

    /// "Jan 6".
    static func short(_ date: Date) -> String { ConsoleCredits.day.string(from: date) }
}

// MARK: - The runner

/// Runs Claude Code's sign-in from a button and says how it went. The command itself is `launch`: the running
/// app sets it to the real one (`Meter.start`); the replay and the renders never do, so neither can start a
/// sign-in. The 5-minute limit is counted on the meter's tick, not a timer of its own.
@MainActor
final class SignInRunner {
    enum Result: Sendable, Equatable { case success, failed(String), notFound }
    /// Starts the command and calls back once with how it ended; returns what stops it.
    typealias Launch = (@escaping @MainActor (Result) -> Void) -> (() -> Void)

    static let timeout: TimeInterval = 300
    /// "Signed in, ends Jan 6" stays up this long, then the notice goes.
    static let doneFor: TimeInterval = 120

    var launch: Launch?
    var clock: () -> Date = Date.init
    var onChange: (() -> Void)?
    var onSignedIn: (() -> Void)?
    private(set) var run = SignInRun.idle
    private var stop: (() -> Void)?
    /// Which start an answer belongs to: one from a sign-in since cancelled or timed out is dropped.
    private var generation = 0

    func start() {
        if case .waiting = run { return }
        guard let launch else {
            run = .failed(reason: "Signing in isn't available here.", at: clock())
            onChange?()
            return
        }
        generation += 1
        let mine = generation
        run = .waiting(since: clock())
        let stop = launch { [weak self] result in self?.finish(result, generation: mine) }
        if case .waiting = run, generation == mine { self.stop = stop }
        onChange?()
    }

    func cancel() {
        guard case .waiting = run else { return }
        end(.idle)
    }

    /// Back to nothing to say (the sign-in moved to Terminal).
    func reset() {
        if case .waiting = run { return end(.idle) }
        guard run != .idle else { return }
        run = .idle
        onChange?()
    }

    func tick(now: Date) {
        switch run {
        case .waiting(let since) where now.timeIntervalSince(since) >= Self.timeout:
            end(.failed(reason: "The browser didn't answer within 5 minutes.", at: now))
        case .done(let at) where now.timeIntervalSince(at) >= Self.doneFor:
            run = .idle
            onChange?()
        default:
            break
        }
    }

    /// Stops the command, if one is running, and says `next`.
    private func end(_ next: SignInRun) {
        generation += 1
        stop?()
        stop = nil
        run = next
        onChange?()
    }

    private func finish(_ result: Result, generation: Int) {
        guard generation == self.generation, case .waiting = run else { return }
        stop = nil
        switch result {
        case .success:
            run = .done(at: clock())
            onSignedIn?()
        case .notFound:
            run = .failed(reason: "Claude Code wasn't found on this Mac.", at: clock())
        case .failed(let reason):
            run = .failed(reason: reason, at: clock())
        }
        onChange?()
    }

    /// The real command: `claude auth login`, with no terminal. Claude Code opens the sign-in page in the
    /// browser and waits for it on a local port; it exits 0 once signed in.
    static let claude: Launch = { done in
        let job = Probe.SignInJob()
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Probe.signIn(job)
            Task { @MainActor in done(result) }
        }
        return { job.cancel() }
    }

    /// The fallback: Terminal, with the command running in it. A small script in the meter's own folder,
    /// opened the way a double-click would. False if it couldn't be written or opened.
    static func openInTerminal() -> Bool {
        guard let claude = Probe.cliPath else { return false }
        let script = Paths.support.appendingPathComponent("sign-in.command")
        let quoted = "'" + claude.replacingOccurrences(of: "'", with: "'\\''") + "'"
        let text = "#!/bin/zsh\n# Written by Claude Meter: runs Claude Code's own sign-in (\(SignInView.command)).\nexec \(quoted) auth login\n"
        do {
            try FileManager.default.createDirectory(at: Paths.support, withIntermediateDirectories: true)
            try text.write(to: script, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
        } catch {
            return false
        }
        return NSWorkspace.shared.open(script)
    }
}

// MARK: - The notice

/// The sign-in's notice: what is wrong (or coming) in words, and the button that fixes it. At the top of
/// the dropdown's Usage tab and of History while there is something to say. Gray like the rest; the title
/// is red only when Claude Code is really signed out.
struct SignInNote: View {
    let v: SignInView
    var start: () -> Void = {}
    var cancel: () -> Void = {}
    var terminal: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(v.title)
                .font(Theme.title)
                .foregroundStyle(v.alarm ? Color.red : Color.primary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            HStack(alignment: .bottom, spacing: 8) {
                Self.words(v.detail)
                    .font(Theme.meta)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                buttons
            }
        }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var buttons: some View {
        switch v.action {
        case .none:
            EmptyView()
        case .start:
            Button("Sign in again", action: start).controlSize(.small).fixedSize()
        case .cancel:
            Button("Cancel", action: cancel).controlSize(.small).fixedSize()
        case .retry:
            VStack(alignment: .trailing, spacing: 4) {
                Button("Try again", action: start).controlSize(.small).fixedSize()
                Button("Open Terminal", action: terminal).controlSize(.small).fixedSize()
                    .help("Opens Terminal with \(SignInView.command) running.")
            }
        }
    }

    /// The sentence with the command set apart as something to type.
    static func words(_ detail: String) -> Text {
        guard let r = detail.range(of: SignInView.command) else { return Text(detail) }
        return Text(detail[..<r.lowerBound])
            + Text(SignInView.command).font(.system(size: 10, design: .monospaced)).foregroundColor(.primary)
            + Text(detail[r.upperBound...])
    }
}

/// Cloud sessions is on but the sessions list hasn't answered for a while (signed out, offline, an error):
/// the dollars since then are this Mac's alone, and the line says so beside them.
struct CloudGapLine: View {
    let since: Date

    static func text(_ since: Date) -> String {
        "Cloud sessions not read since \(Fmt.when(since)): dollars since then are this Mac's only."
    }

    var body: some View {
        Text(Self.text(since))
            .font(Theme.meta)
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}
