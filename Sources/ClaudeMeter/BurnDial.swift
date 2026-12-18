import SwiftUI

// The burn-rate dial (1.5; Vinnie, 2026-12-17: "a meter/dial thing like the vitals dials ... that shows your
// current burn rate of tokens"). A gauge drawn the way the Vitals menu bar dials are (an arc a little over a
// half circle, a needle from a hub, round ends, one ink), showing how fast Claude is being used right now:
// the last 15 minutes as a rate (`BurnRate`, worked out in `Meter.burnRate`).
//
// He said tokens. This Mac's logs have tokens; a cloud session has only its dollars (Anthropic's sessions list
// gives `cost_usd`, no token counts), and most of his work runs in the cloud. So the needle goes by dollars an
// hour, this Mac and cloud together (Burning now's own number), and the words beside it give this Mac's tokens
// a minute and the cloud's dollars an hour, each named. No token count is ever made up for the cloud.
//
// It sits in the header of the Burning now card, beside the title (look a of the three he was shown on
// 2026-12-17; he kept a, and the other two and the `--dial` render switch were taken out). A full dial is his
// busiest 15 minutes of the last 7 days.
// Grayscale: the rate has no good or bad, so nothing here is coloured. The needle moves (eased) only as the
// number changes while the dropdown is open, and not under Reduce Motion.

// MARK: - The gauge

/// A Vitals-style gauge with its needle at `fraction` (0 at the left end, 1 at the right). Proportions are the
/// Vitals dials' (`StatusIcon.drawDial` there): the arc runs 200° from just under the left horizon to just
/// under the right, the line is a quarter of the radius, the needle stops 0.3 of the radius short of the arc.
struct DialGauge: View {
    let fraction: Double
    var radius: CGFloat = 9
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let line = radius * Self.lineRatio
        let shown = min(1, max(0, fraction.isFinite ? fraction : 0))
        ZStack {
            DialArc().stroke(Color.primary.opacity(0.32), style: StrokeStyle(lineWidth: line, lineCap: .round))
            DialNeedle(fraction: shown).stroke(Color.primary.opacity(0.85), style: StrokeStyle(lineWidth: line, lineCap: .round))
            DialHub().fill(Color.primary.opacity(0.85))
        }
        .frame(width: 2 * radius + line, height: radius * (1 + Self.dip) + line)
        .animation(reduceMotion ? nil : .smooth(duration: 0.35), value: shown)
        .accessibilityHidden(true) // the words beside it carry the numbers
    }

    fileprivate static let lineRatio: CGFloat = 0.25
    /// How far below the hub the arc's ends sit: sin 10°.
    fileprivate static let dip: CGFloat = 0.174

    /// The hub and the arc's radius for a dial drawn in `rect`.
    fileprivate static func geometry(_ rect: CGRect) -> (hub: CGPoint, radius: CGFloat) {
        let radius = rect.width / (2 + lineRatio)
        return (CGPoint(x: rect.midX, y: rect.minY + radius * lineRatio / 2 + radius), radius)
    }

    /// The direction of `fraction` along the scale, in radians, counter-clockwise from the right.
    fileprivate static func angle(_ fraction: Double) -> CGFloat {
        CGFloat(190 - 200 * fraction) * .pi / 180
    }

    fileprivate static func point(_ hub: CGPoint, _ radius: CGFloat, _ fraction: Double) -> CGPoint {
        let a = angle(fraction)
        return CGPoint(x: hub.x + radius * cos(a), y: hub.y - radius * sin(a))
    }
}

private struct DialArc: Shape {
    func path(in rect: CGRect) -> Path {
        let (hub, radius) = DialGauge.geometry(rect)
        var p = Path()
        for i in 0...60 {
            let at = DialGauge.point(hub, radius, Double(i) / 60)
            if i == 0 { p.move(to: at) } else { p.addLine(to: at) }
        }
        return p
    }
}

private struct DialNeedle: Shape {
    var fraction: Double
    var animatableData: Double {
        get { fraction }
        set { fraction = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let (hub, radius) = DialGauge.geometry(rect)
        var p = Path()
        p.move(to: hub)
        p.addLine(to: DialGauge.point(hub, radius * 0.7, fraction))
        return p
    }
}

private struct DialHub: Shape {
    func path(in rect: CGRect) -> Path {
        let (hub, radius) = DialGauge.geometry(rect)
        let r = radius * 0.23
        return Path(ellipseIn: CGRect(x: hub.x - r, y: hub.y - r, width: 2 * r, height: 2 * r))
    }
}

// MARK: - Words

/// What the dial's numbers say.
enum BurnWords {
    static func tokens(_ perMinute: Double) -> String { Fmt.tokens(Int(perMinute.rounded())) }

    /// "$26.69/hr · +2.4%/hr", the Burning now total; the % once a cap is known.
    static func total(_ r: BurnRate) -> String {
        "\(Fmt.dollars(r.perHour))/hr" + (r.pctPerHour.map { " · +\(Fmt.rate($0))%/hr" } ?? "")
    }

    /// Whether anything at all was logged or booked in the last 15 minutes.
    static func quiet(_ r: BurnRate) -> Bool { r.perHour < 0.005 && r.macTokensPerMinute < 1 }

    /// Where the burn is, each part named: "412k tok/min this Mac · $18.40/hr cloud". Tokens only for this
    /// Mac (the sessions list has none); a cloud that isn't read is said, never shown as nothing.
    static func parts(_ r: BurnRate) -> String {
        let mac = r.macTokensPerMinute >= 1 ? "\(tokens(r.macTokensPerMinute)) tok/min this Mac" : nil
        switch r.cloud {
        case .notRead:
            return (mac ?? "This Mac quiet") + " · cloud not read"
        case .counted where r.cloudPerHour >= 0.005:
            let cloud = "\(Fmt.dollars(r.cloudPerHour))/hr cloud"
            return mac.map { "\($0) · \(cloud)" } ?? "\(cloud) · this Mac quiet"
        default:
            return mac ?? "Nothing in the last 15 minutes"
        }
    }

    /// What a full dial is.
    static func full(_ r: BurnRate) -> String {
        r.atFloor ? "A full dial is \(Fmt.dollars(r.fullPerHour))/hr; nothing in the last 7 days was busier."
                  : "A full dial is \(Fmt.dollars(r.fullPerHour))/hr, your busiest 15 minutes of the last 7 days."
    }

    private static func macLine(_ r: BurnRate) -> String {
        "This Mac: \(tokens(r.macTokensPerMinute)) tokens a minute (\(Fmt.dollars(r.macPerHour))/hr)."
    }

    private static func cloudLine(_ r: BurnRate) -> String? {
        switch r.cloud {
        case .off: nil
        case .notRead: "Cloud sessions aren't being read right now, so this is this Mac's alone."
        case .counted: "Cloud sessions: \(Fmt.dollars(r.cloudPerHour))/hr. Anthropic's list gives their dollars, not their tokens."
        }
    }

    /// The tooltip: what is counted, each part, and what the scale means.
    static func tip(_ r: BurnRate, window: String, scale: String) -> String {
        var lines = ["Burn rate over the last 15 minutes: \(Fmt.dollars(r.perHour)) an hour at pay-as-you-go prices"
                     + (r.cloud == .counted ? ", this Mac and cloud sessions together." : ", on this Mac.")]
        if let pct = r.pctPerHour { lines.append("That is \(Fmt.rate(pct))% of the \(window) an hour.") }
        lines.append(macLine(r))
        if let cloud = cloudLine(r) { lines.append(cloud) }
        lines.append(scale)
        return lines.joined(separator: "\n")
    }

    static func spoken(_ r: BurnRate, window: String) -> String {
        if quiet(r) { return "nothing in the last 15 minutes" + (r.cloud == .notRead ? ", cloud sessions not read" : "") }
        var parts = ["\(Fmt.dollars(r.perHour)) per hour"]
        if let pct = r.pctPerHour { parts.append("\(Fmt.rate(pct)) percent of the \(window) per hour") }
        parts.append("this Mac \(tokens(r.macTokensPerMinute)) tokens a minute")
        switch r.cloud {
        case .off: break
        case .notRead: parts.append("cloud sessions not read")
        case .counted: parts.append("cloud sessions \(Fmt.dollars(r.cloudPerHour)) per hour")
        }
        return parts.joined(separator: ", ")
    }
}

// MARK: - On the Burning now card

/// Burning now's header with the dial: the dial, the title and the total, and under the title where the burn
/// is. It stays when nothing is burning (the needle at rest, on one line), so the dial has one place.
struct BurnHeader: View {
    let r: BurnRate
    /// What the %/hr is of: "week" or "5-hour window".
    let window: String

    var body: some View {
        HStack(alignment: .center, spacing: 7) {
            DialGauge(fraction: r.fraction, radius: 11)
            if BurnWords.quiet(r) {
                // Nothing burning: one line, the needle at rest and the reason beside the title.
                Text("Burning now").font(Theme.title)
                Spacer(minLength: 6)
                Text(BurnWords.parts(r))
                    .font(Theme.meta).foregroundStyle(.secondary)
                    .lineLimit(1).minimumScaleFactor(0.85)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("Burning now").font(Theme.title)
                        Spacer(minLength: 0)
                        Text(BurnWords.total(r)).font(Theme.meta).monospacedDigit().foregroundStyle(.secondary)
                    }
                    Text(BurnWords.parts(r))
                        .font(Theme.meta).monospacedDigit().foregroundStyle(.secondary)
                        .lineLimit(1).minimumScaleFactor(0.85)
                }
            }
        }
        .contentShape(Rectangle())
        .help(BurnWords.tip(r, window: window, scale: BurnWords.full(r)))
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isHeader)
        .accessibilityLabel("Burning now")
        .accessibilityValue(BurnWords.spoken(r, window: window)
                            + ". The dial is at \(Fmt.pct(r.fraction * 100)). " + BurnWords.full(r))
    }
}

// MARK: - Fixtures

extension Fixtures {
    /// A made-up state's dial, from its Burning now rows: the dollars are the rows', the tokens and the busiest
    /// 15 minutes invented to match. A state that sets its own is left alone.
    static func withBurnRate(_ snapshot: Snapshot) -> Snapshot {
        var s = snapshot
        guard s.loaded, s.burnRate == BurnRate() else { return s }
        var r = BurnRate()
        r.perHour = s.burning.reduce(0) { $0 + $1.perHour }
        r.cloudPerHour = s.burning.filter(\.cloud).reduce(0) { $0 + $1.perHour }
        r.macTokensPerMinute = (r.macPerHour * 45_000).rounded()
        if s.calibrated { r.pctPerHour = s.burning.compactMap(\.pctPerHour).reduce(0, +) }
        r.peakPerHour = max(r.perHour * 1.7, 90)
        r.cloud = s.signIn.phase == .out || s.cloudGap != nil ? .notRead : .counted
        s.burnRate = r
        return s
    }
}
