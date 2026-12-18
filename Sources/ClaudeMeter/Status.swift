import Foundation
import ServiceManagement
import UserNotifications

/// `ClaudeMeter --status`: how the app is set up and what it last knew, for checking from a
/// terminal. Run it from the installed app so login-item and notification state are its own.
enum Status {
    static func print() {
        let done = DispatchSemaphore(value: 0)
        Task.detached {
            Swift.print(await report())
            done.signal()
        }
        if done.wait(timeout: .now() + 10) == .timedOut {
            Swift.print("timed out waiting for macOS (notification settings)")
        }
    }

    /// For the uninstall script: a login item outlives the app it points at otherwise.
    static func unregisterLogin() {
        do {
            try SMAppService.mainApp.unregister()
            Swift.print("open at login: removed")
        } catch {
            Swift.print("open at login: \(error.localizedDescription)")
        }
    }

    /// Asked with its own time limit: a macOS that doesn't answer costs this one line, not the report.
    private static func notificationStatus() -> UNAuthorizationStatus? {
        let answered = DispatchSemaphore(value: 0)
        nonisolated(unsafe) var status: UNAuthorizationStatus?
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            status = settings.authorizationStatus
            answered.signal()
        }
        return answered.wait(timeout: .now() + 5) == .success ? status : nil
    }

    private static func report() async -> String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
        var lines = ["Claude Meter \(version)"]

        switch SMAppService.mainApp.status {
        case .enabled: lines.append("open at login: on")
        case .notRegistered: lines.append("open at login: off")
        case .requiresApproval: lines.append("open at login: waiting for approval (System Settings → General → Login Items)")
        case .notFound: lines.append("open at login: app not found (run this from the installed app)")
        @unknown default: lines.append("open at login: unknown")
        }

        if Bundle.main.bundleIdentifier != nil {
            let state: String
            switch notificationStatus() {
            case nil: state = "no answer from macOS"
            case .authorized, .provisional: state = "allowed"
            case .denied: state = "denied (System Settings → Notifications → Claude Meter)"
            case .notDetermined: state = "not asked yet"
            @unknown default: state = "unknown"
            }
            lines.append("notifications: \(state)")
        }
        let prefs = UserDefaults.standard
        lines.append("notifications setting: \(prefs.object(forKey: "notifications") as? Bool ?? true ? "on" : "off")")

        lines.append("claude CLI: \(Probe.cliPath ?? "not found")")

        let store = StateStore()
        let state = store.state
        if let note = store.recovery { lines.append("state file: \(note)") }
        if let r = state.lastExact {
            let age = Int(max(0, Date().timeIntervalSince(r.at)) / 60) // not "-1m" for one stamped a little ahead
            let windows = [("5h", r.fiveHour), ("week", r.weekly)]
                .compactMap { name, w in w.map { "\(name) \(Fmt.pct($0.pct))" } }
                .joined(separator: ", ")
            lines.append("last exact reading: \(windows) from \(r.source), \(age)m ago")
        } else {
            lines.append("last exact reading: none")
        }
        // Ultra, once Anthropic verifies the account: what the usage reports said of the 5-hour (session) limit.
        if let gone = state.fiveHourGoneSince {
            lines.append("5-hour limit: none since \(Fmt.when(gone)) (usage reports list no session limit)")
        } else if let at = state.sessionReadAt {
            lines.append(state.noSessionReads > 0
                ? "5-hour limit: missing from the last usage report (\(Fmt.when(at))), switching after a second"
                : "5-hour limit: listed in the usage report (\(Fmt.when(at)))")
        }
        if let f = state.fable {
            let age = Int(max(0, Date().timeIntervalSince(f.at ?? state.fableChecked ?? Date())) / 60)
            var line = "fable limit: \(Fmt.pct(f.pct)) of its week, \(age)m ago"
            if let none = state.fableNone, none > (f.at ?? .distantPast) { line += " (the last report listed no Fable limit)" }
            lines.append(line)
        } else {
            lines.append("fable limit: " + (state.fableNone != nil ? "none on this plan" : "not read yet"))
        }
        // With no 5-hour limit the title shows the week whatever this says (`Meter.recompute`).
        lines.append("weekly in title: " + (state.fiveHourGoneSince != nil ? "always (no 5-hour limit)"
            : prefs.bool(forKey: "showWeeklyInTitle") ? "on" : "off"))
        // The menu bar's cap warning as the file holds it for other tools (the usage band), not worked out here.
        if let c = state.capWarning {
            let age = Int(max(0, Date().timeIntervalSince(c.at)) / 60)
            let window = c.window == .week ? "week" : "5-hour window"
            let resets = c.resetsAt.map { ", resets \(Fmt.when($0))" } ?? ""
            var line = "shared cap warning: " + (c.capAt.map { "\(window) caps \(Fmt.when($0))" } ?? "none (\(window))")
                + "\(resets), worked out \(age)m ago"
            // Written at least every 10 minutes while the app runs (`CapWarning.refresh`).
            if Date().timeIntervalSince(c.at) > CapWarning.refresh + 300 { line += " (old: is Claude Meter running?)" }
            lines.append(line)
        } else {
            lines.append("shared cap warning: not written yet (written by 1.2 and later, once the logs are read)")
        }
        // The statusline only runs in terminal Claude Code sessions, never in the desktop app.
        lines.append("statusline: " + (state.tapSeen.map { "last reading \(Fmt.when($0))" } ?? "no readings yet")
            + " (runs only in terminal Claude Code sessions)")
        if let error = state.probeError { lines.append("probe: failing (\(error))") }
        // Claude Code's sign-in, as the running app last read it from the keychain record (dates only).
        if let record = state.signIn {
            let v = SignInView.make(record: record, probeSignedOut: state.probeError.map(Probe.isSignedOut) ?? false, now: Date())
            let age = Int(max(0, Date().timeIntervalSince(record.checkedAt)) / 60)
            lines.append("sign-in: \(v.statusLine), checked \(age)m ago")
        } else {
            lines.append("sign-in: not read yet (read by 1.4 and later, within seconds of launch)")
        }
        lines += CloudSessions.statusLines(state: state)
        lines += PlanCredits.statusLines()
        lines += ConsoleCredits.statusLines()
        // Saved files that wouldn't read, kept rather than written over (`StateStore`, `CloudSessions.save`), and the
        // copy state.json goes back to when that happens.
        let kept = ((try? FileManager.default.contentsOfDirectory(atPath: Paths.support.path)) ?? []).filter { $0.contains(".unreadable-") }
        if !kept.isEmpty { lines.append("kept, couldn't be read: \(kept.sorted().joined(separator: ", ")) (in \(Paths.support.path))") }
        let backupAt = (try? StateStore.backup.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        lines.append("state backup: " + (backupAt.map { "saved \(Fmt.when($0))" } ?? "none yet (written by 1.5 and later)"))
        let caps = [("5h", state.calibration.cap5h), ("week", state.calibration.capWeek)]
            .compactMap { name, cap in cap.map { "\(name) \(Fmt.dollars($0))" } }
        lines.append("calibrated caps: " + (caps.isEmpty ? "none yet" : caps.joined(separator: ", ")))
        for (window, name) in [("5h", "5h"), ("week", "weekly")] {
            let recent = (state.checks ?? []).filter { $0.window == window }.suffix(20)
            guard !recent.isEmpty else { continue }
            let typical = recent.map { abs($0.estimated - $0.exact) }.reduce(0, +) / Double(recent.count)
            lines.append(String(format: "accuracy, %@: ±%.1f pts over the last %d checks", name, typical, recent.count))
        }
        return lines.joined(separator: "\n")
    }
}
