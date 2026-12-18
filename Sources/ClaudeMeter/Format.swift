import AppKit
import Foundation

enum Fmt {
    /// What a number that isn't one (NaN, infinite: a division by zero upstream) shows as, rather than "nan" or a crash.
    static let unknown = "—"

    /// Each unit up to where its rounding would show 1000 of it ("$1000", "1000k"), the next one from there.
    /// Below zero the sign goes first ("-$5.00", not "$-5.00").
    static func dollars(_ v: Double) -> String {
        guard v.isFinite else { return unknown }
        if v < 0 { return "-" + dollars(-v) }
        if v == 0 { return "$0" }
        if v >= 999_950 { return String(format: "$%.1fM", v / 1e6) }
        if v >= 999.5 { return String(format: "$%.1fk", v / 1000) }
        if v >= 99.995 { return String(format: "$%.0f", v) }
        return String(format: "$%.2f", v)
    }

    static func tokens(_ n: Int) -> String {
        let v = Double(n)
        if v >= 999_500_000 { return String(format: "%.1fB", v / 1e9) }
        if v >= 99_950_000 { return String(format: "%.0fM", v / 1e6) }
        if v >= 999_500 { return String(format: "%.1fM", v / 1e6) }
        if v >= 1e3 { return String(format: "%.0fk", v / 1e3) }
        return "\(n)"
    }

    /// Time left: a duration, or "<1m" in the last minute rather than "0m" with seconds still to go.
    static func left(_ seconds: TimeInterval) -> String { seconds < 60 ? "<1m" : duration(seconds) }

    /// `Int(_:)` traps on NaN and infinity, so those never reach it.
    static func pct(_ v: Double) -> String { v.isFinite ? "\(Int(v.rounded()))%" : unknown }

    /// A rate: one decimal while it is small enough for the decimal to matter.
    static func rate(_ v: Double) -> String { v.isFinite ? String(format: v < 10 ? "%.1f" : "%.0f", v) : unknown }

    /// "32m", "3h10m", "5d 20h". Minutes are cut, not rounded, so 59m59s is "59m", never "60m" or "23h60m".
    static func duration(_ seconds: TimeInterval) -> String {
        // Endless has no length to show, and `Int(_:)` would trap on it. `max` takes NaN and minus infinity to 0,
        // and the 31-year ceiling keeps any other number in range.
        if seconds == .infinity { return unknown }
        let m = Int(min(max(0, seconds), 1e9) / 60)
        if m < 60 { return "\(m)m" }
        if m < 1440 { return String(format: "%dh%02dm", m / 60, m % 60) }
        return "\(m / 1440)d \(m % 1440 / 60)h"
    }

    /// Localized templates, so a 24-hour clock setting is honoured, and time zone and locale
    /// that follow the system: the app runs for days, across trips and DST.
    /// A formatter keeps the pattern its template came to when it was made, whatever the locale does later, so
    /// each is made on first use and dropped when macOS says the locale changed (the region, or the 12/24-hour
    /// clock): the next use makes it again (1.5). Before, the clocks kept the old style until a relaunch.
    private final class Formatters: @unchecked Sendable {
        private let lock = NSLock()
        private var made: [String: DateFormatter] = [:]
        private var count = 0

        init() {
            // Never removed: this lives as long as the process does.
            NotificationCenter.default.addObserver(forName: NSLocale.currentLocaleDidChangeNotification, object: nil,
                                                   queue: nil) { [weak self] _ in
                guard let self else { return }
                self.lock.lock()
                self.made.removeAll()
                self.lock.unlock()
            }
        }

        /// How many formatters have been made so far (for the replay's check that a locale change drops them).
        var builds: Int {
            lock.lock()
            defer { lock.unlock() }
            return count
        }

        func string(_ template: String, from date: Date) -> String {
            lock.lock()
            defer { lock.unlock() }
            if let f = made[template] { return f.string(from: date) }
            let f = DateFormatter()
            f.locale = .autoupdatingCurrent
            f.timeZone = .autoupdatingCurrent
            f.setLocalizedDateFormatFromTemplate(template)
            made[template] = f
            count += 1
            return f.string(from: date)
        }
    }
    private static let formatters = Formatters()
    /// Internal for the replay's synthetic check.
    static var formatterBuilds: Int { formatters.builds }

    private enum Template {
        static let time = "jmm", dayTime = "EEEjmm", dateTime = "MMMdjmm", weekday = "EEE", weekdayDate = "EEEMMMd", monthDay = "MMMd"
    }

    /// "Wed, Jan 6": a day with its weekday, for a date days or weeks out (the sign-in's end).
    static func day(_ date: Date) -> String { formatters.string(Template.weekdayDate, from: date) }

    /// "Nov 11": a day of the year, for the credits cards and the sign-in notice.
    static func monthDay(_ date: Date) -> String { formatters.string(Template.monthDay, from: date) }

    /// The time of day with AM or PM ("10:49 AM"), for the title's run-out time (asked for 2026-11-04: a bare
    /// "10:49" doesn't say which). A 24-hour clock has no period and reads as before.
    static func periodClock(_ date: Date) -> String {
        formatters.string(Template.time, from: Date(timeIntervalSince1970: (date.timeIntervalSince1970 / 60).rounded() * 60))
    }
    /// "Sun 9:40 AM": the same with its weekday, for a run-out that isn't today.
    static func periodDayClock(_ date: Date) -> String { formatters.string(Template.weekday, from: date) + " " + periodClock(date) }

    /// The widest the menu bar title's text can be: 178.5 pt right of the notch beside the 58 pt Vitals dials,
    /// less the ring and its gaps (38.5 pt), measured with the real font and formatter.
    static let titleTextBudget = 140.0
    private static let titleFont = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
    static func titleWidth(_ text: String) -> Double {
        Double(NSAttributedString(string: text, attributes: [.font: titleFont]).size().width)
    }
    /// The first of `candidates` (longest first) that fits beside the notch; the last if none does.
    static func fittingTitle(_ candidates: [String]) -> String {
        candidates.first { titleWidth($0) <= titleTextBudget } ?? candidates.last ?? ""
    }

    /// "3:50 PM" today, "Wed 3:50 PM" within six days, "Sep 30, 3:50 PM" beyond.
    static func when(_ date: Date) -> String {
        // The API reports resets like 18:59:59.5; show the minute it means.
        let date = Date(timeIntervalSince1970: (date.timeIntervalSince1970 / 60).rounded() * 60)
        if Calendar.current.isDateInToday(date) { return formatters.string(Template.time, from: date) }
        if abs(date.timeIntervalSinceNow) < 6 * 86400 { return formatters.string(Template.dayTime, from: date) }
        return formatters.string(Template.dateTime, from: date)
    }

    static func ago(_ date: Date) -> String {
        let s = Date().timeIntervalSince(date)
        if s < 90 { return "just now" }
        return duration(s) + " ago"
    }

    /// "claude-opus-5-5" -> "Opus 5.5", "claude-haiku-4-5-20251001" -> "Haiku 4.5",
    /// and the older order "claude-3-5-sonnet-20241022" -> "Sonnet 3.5"
    static func model(_ id: String) -> String {
        // "[1m]" and similar mark a variant, not a version.
        // A vendor's prefix ("us.anthropic.") isn't part of the name.
        let base = Pricing.bare(id).split(separator: "[").first.map(String.init) ?? id
        var parts = base.split(separator: "-").map(String.init)
        if parts.first == "claude" { parts.removeFirst() }
        func isVersion(_ s: String) -> Bool { s.count <= 2 && Int(s) != nil }
        guard let at = parts.firstIndex(where: { !isVersion($0) }) else { return id }
        var version = parts[(at + 1)...].prefix(while: isVersion)
        if version.isEmpty { version = ArraySlice(parts[..<at].filter(isVersion)) }
        let name = parts[at].capitalized
        return version.isEmpty ? name : "\(name) \(version.joined(separator: "."))"
    }
}
