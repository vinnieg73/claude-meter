import SwiftUI

/// History's "Value this week": the week so far at pay-as-you-go prices, as a multiple of what the
/// plan costs for a week, then each day and each model. Grayscale: this Mac dark, the cloud mid gray,
/// Other (the estimate) striped, and the plan's week a marker across the bar.
struct WeekValueSection: View {
    let h: History
    let plan: Plan

    static let symbol = "dollarsign.circle"
    /// This Mac's part, the cloud sessions', and the plan's week. Other is `OtherFill`: stripes, as an
    /// estimate, so it can't be read as a third shade of the same thing.
    static let macColor = Color.primary.opacity(0.75)
    static let cloudColor = Color.primary.opacity(0.38)
    static let planColor = Color.primary

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HistoryHeader(symbol: Self.symbol, title: "Value this week", detail: h.value.map(Self.span))
            if let v = h.value {
                hero(v)
                ValueBar(v: v, plan: plan)
                legend(v)
                if let apps = h.surfaces {
                    Text("Anthropic's split of the week by app: " + PlanCredits.surfaceText(apps, short: false))
                        .font(Theme.meta).monospacedDigit().foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ValueDays(days: v.days)
                    .padding(.top, 2)
                if !v.models.isEmpty { models(v) }
            } else {
                noReading
            }
        }
    }

    /// "began 6 hours ago · resets Dec 24 at 2:55 PM". How long ago, not a weekday: a week that began on a
    /// Sunday also resets on one, and "since Sun · resets Sun" read as the same day.
    static func span(_ v: WeekValue) -> String {
        let age = max(0, Date().timeIntervalSince(v.begin))
        let hours = Int(age / 3600)
        let ago = age < 3600 ? "\(max(1, Int(age / 60))) min ago"
            : hours < 24 ? (hours == 1 ? "1 hour ago" : "\(hours) hours ago")
            : hours % 24 == 0 ? "\(hours / 24)d ago" : "\(hours / 24)d \(hours % 24)h ago"
        // Anthropic reset it early: the week counts from then, short of its seven days.
        let early = v.resets.timeIntervalSince(v.begin) < 7 * 86400 - 3600
        return (early ? "reset early " : "began ") + ago + " · resets " + Fmt.when(v.resets)
    }

    // MARK: - Hero

    private func hero(_ v: WeekValue) -> some View {
        let estimated = v.elsewhere != nil
        return HStack(alignment: .lastTextBaseline, spacing: 22) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    if estimated { Text("~").font(Self.unit).opacity(0.65) }
                    Text(Fmt.dollars(v.total)).font(Self.big)
                }
                Text("at pay-as-you-go prices").font(Theme.meta).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Worth \(estimated ? "about " : "")\(Fmt.dollars(v.total)) at pay-as-you-go prices")
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text(Self.multiple(v.total, plan)).font(Self.mid)
                    Text("×").font(Self.unit)
                }
                Text("what \(plan.name) costs for a week (\(Self.price(plan.weeklyPrice)))")
                    .font(Theme.meta).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(Self.multiple(v.total, plan)) times what \(plan.name) costs for a week, \(Self.price(plan.weeklyPrice))")
            Spacer(minLength: 0)
        }
        .lineLimit(1)
    }

    private static let big = Font.system(size: 28, weight: .semibold, design: .rounded).monospacedDigit()
    private static let mid = Font.system(size: 20, weight: .semibold, design: .rounded).monospacedDigit()
    private static let unit = Font.system(size: 15, weight: .semibold, design: .rounded)

    /// "11.7", or "268" once the decimal stops mattering.
    static func multiple(_ total: Double, _ plan: Plan) -> String {
        let x = total / plan.weeklyPrice
        return String(format: x < 100 ? "%.1f" : "%.0f", x)
    }

    /// A plan's price in whole dollars ("$46"), with cents only under $10 ("$4.62").
    static func price(_ v: Double) -> String { v >= 10 ? "$\(Int(v.rounded()))" : Fmt.dollars(v) }

    // MARK: - Legend and models

    /// Four entries can outgrow the line; then the shorter names. The amounts are rounded alike (whole
    /// dollars from $10, as the day columns are), so "$502" and "$67" don't sit beside "$67.00".
    private func legend(_ v: WeekValue) -> some View {
        ViewThatFits(in: .horizontal) {
            legendLine(v, short: false)
            legendLine(v, short: true)
        }
        .font(Theme.meta).monospacedDigit()
        .lineLimit(1)
    }

    private func legendLine(_ v: WeekValue, short: Bool) -> some View {
        HStack(spacing: short ? 12 : 16) {
            LegendEntry(key: .mac, name: short ? "This Mac" : "This Mac's Claude Code", amount: Self.short(v.mac))
            if let c = v.cloud, c > 0 {
                LegendEntry(key: .cloud, name: short ? "Cloud" : "Cloud sessions", amount: Self.short(c))
            }
            if let e = v.elsewhere {
                LegendEntry(key: .other, name: "Other", amount: "~" + Self.short(e))
            }
            LegendEntry(key: .plan, name: short ? "Plan's week" : "Your plan's week", amount: Self.price(plan.weeklyPrice))
        }
        .fixedSize()
    }

    /// Whole dollars from $10 ("$112", "$4.20"), so short amounts line up.
    static func short(_ v: Double) -> String {
        v >= 10 && v < 999.5 ? "$\(Int(v.rounded()))" : Fmt.dollars(v)
    }

    private func models(_ v: WeekValue) -> some View {
        var text = AttributedString(v.modelsCloud ? "By model: " : "By model on this Mac: ")
        for (i, m) in v.models.prefix(4).enumerated() {
            if i > 0 { text += AttributedString(" · ") }
            var name = AttributedString(m.id)
            name.foregroundColor = .primary
            name.font = Font.system(size: 11, weight: .medium)
            text += name + AttributedString(" \(Fmt.dollars(m.cost))")
        }
        return Text(text)
            .font(Theme.row).monospacedDigit().foregroundStyle(.secondary)
            .lineLimit(1).truncationMode(.tail)
    }

    // MARK: - No reading

    private var noReading: some View {
        HStack(spacing: 5) {
            Image(systemName: Self.symbol)
                .font(.system(size: 10, weight: .semibold))
                .accessibilityHidden(true)
            Text("No weekly reading yet.")
        }
        .font(Theme.row)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, minHeight: 36)
        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Theme.surface))
    }
}

/// A legend entry: its key drawn as the bar draws it, the name, and the amount in the primary colour.
private struct LegendEntry: View {
    enum Key { case mac, cloud, other, plan }
    let key: Key
    let name: String
    let amount: String

    var body: some View {
        HStack(spacing: 4) {
            swatch.accessibilityHidden(true)
            Text(name).foregroundStyle(.secondary)
            Text(amount).foregroundStyle(.primary)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var swatch: some View {
        let square = RoundedRectangle(cornerRadius: 2, style: .continuous)
        switch key {
        case .mac: square.fill(WeekValueSection.macColor).frame(width: 9, height: 9)
        case .cloud: square.fill(WeekValueSection.cloudColor).frame(width: 9, height: 9)
        case .other: OtherFill().clipShape(square).frame(width: 9, height: 9)
        // The plan's week is a marker on the bar, not a part of it: drawn as the marker.
        case .plan: PlanMarker(height: 11)
        }
    }
}

/// Other, the estimate: a light fill under diagonal stripes.
private struct OtherFill: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.primary.opacity(0.1)))
            var stripes = Path()
            var x = -size.height
            while x < size.width {
                stripes.move(to: CGPoint(x: x, y: size.height))
                stripes.addLine(to: CGPoint(x: x + size.height, y: 0))
                x += 3.5
            }
            context.stroke(stripes, with: .color(.primary.opacity(0.42)), lineWidth: 1)
        }
    }
}

/// The plan's week: a bar in the primary colour, cut out of what is behind it so it shows on any part.
private struct PlanMarker: View {
    let height: CGFloat

    var body: some View {
        Capsule().fill(WeekValueSection.planColor)
            .frame(width: 2, height: height)
            .padding(.horizontal, 1.5)
            .background(Capsule().fill(Color(nsColor: .windowBackgroundColor)))
    }
}

// MARK: - Bar

/// This Mac, then the cloud sessions, then Other, on one track, a hairline apart, with the plan's week
/// as a marker standing past the track's edges. Scaled to whichever is longer, so a light week's marker
/// still lands on the track.
private struct ValueBar: View {
    let v: WeekValue
    let plan: Plan

    private static let height: CGFloat = 10
    /// How far the marker stands past the track, above and below.
    private static let overhang: CGFloat = 4

    var body: some View {
        let scale = max(v.total, plan.weeklyPrice, 0.01)
        GeometryReader { geo in
            // The parts share what is left of the track once the hairline gaps between them are taken out.
            let parts = [v.mac, v.cloud ?? 0, v.elsewhere ?? 0].filter { $0 > 0 }.count
            let w = max(0, geo.size.width - 1.5 * CGFloat(max(0, parts - 1)))
            // The marker is 5 pt wide with its cut-out, centred on the plan's week and kept on the track.
            let marker = min(max(w * plan.weeklyPrice / scale - 2.5, 0), w - 5)
            ZStack(alignment: .leading) {
                HStack(spacing: 1.5) {
                    if v.mac > 0 { Rectangle().fill(WeekValueSection.macColor).frame(width: w * v.mac / scale) }
                    if let c = v.cloud, c > 0 { Rectangle().fill(WeekValueSection.cloudColor).frame(width: w * c / scale) }
                    if let e = v.elsewhere, e > 0 { OtherFill().frame(width: w * e / scale) }
                    Spacer(minLength: 0)
                }
                .frame(width: geo.size.width, height: Self.height)
                .background(Theme.track)
                .clipShape(Capsule())
                PlanMarker(height: Self.height + 2 * Self.overhang)
                    .offset(x: marker)
            }
        }
        .frame(height: Self.height + 2 * Self.overhang)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("This week's value against the plan")
        .accessibilityValue(spoken)
    }

    private var spoken: String {
        var parts = ["This Mac \(Fmt.dollars(v.mac))"]
        if let c = v.cloud, c > 0 { parts.append("cloud sessions \(Fmt.dollars(c))") }
        if let e = v.elsewhere { parts.append("other about \(Fmt.dollars(e))") }
        parts.append("your plan's week \(WeekValueSection.price(plan.weeklyPrice))")
        return parts.joined(separator: ", ")
    }
}

// MARK: - Days

/// A column per local day: this Mac's and the cloud's amount over its bar, the cloud stacked on this
/// Mac (Other can't be split by day). Days still to come are stubs; today's label is bold.
private struct ValueDays: View {
    let days: [ValueDay]

    private static let tallest: CGFloat = 56
    private static let amount = Font.system(size: 9.5)

    var body: some View {
        let top = max(days.map { $0.mac + $0.cloud }.max() ?? 0, 0.01)
        HStack(alignment: .bottom, spacing: 8) {
            ForEach(days) { d in column(d, top: top) }
        }
    }

    private func column(_ d: ValueDay, top: Double) -> some View {
        let cal = Calendar.current
        let today = cal.isDateInToday(d.day)
        // A reset at a time of day spans eight dates, so its weekday shows twice: those two carry the date.
        let twice = days.filter { cal.component(.weekday, from: $0.day) == cal.component(.weekday, from: d.day) }.count > 1
        let label = twice ? d.day.formatted(.dateTime.weekday(.abbreviated).day()) : d.day.formatted(.dateTime.weekday(.abbreviated))
        let empty = d.future || d.before
        let total = d.mac + d.cloud
        return VStack(spacing: 3) {
            Text(empty ? " " : WeekValueSection.short(total))
                .font(Self.amount).monospacedDigit().foregroundStyle(.secondary)
                .lineLimit(1).fixedSize()
            Group {
                if empty || total <= 0 {
                    Rectangle().fill(Theme.track).frame(height: 3)
                } else {
                    VStack(spacing: 0) {
                        if d.cloud > 0 {
                            Rectangle().fill(WeekValueSection.cloudColor).frame(height: max(1, Self.tallest * d.cloud / top))
                        }
                        if d.mac > 0 {
                            Rectangle().fill(WeekValueSection.macColor).frame(height: max(1, Self.tallest * d.mac / top))
                        }
                    }
                }
            }
            .frame(maxWidth: 34)
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 3, topTrailingRadius: 3, style: .continuous))
            Text(label)
                .font(.system(size: 10, weight: today ? .semibold : .regular))
                .foregroundStyle(today ? Color.primary : empty ? Color.secondary.opacity(0.6) : Color.secondary)
                .lineLimit(1).fixedSize()
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(today ? "Today" : d.day.formatted(.dateTime.weekday(.wide).month(.wide).day()))
        .accessibilityValue(empty ? "nothing yet" : spoken(d))
    }

    private func spoken(_ d: ValueDay) -> String {
        d.cloud > 0 ? "\(Fmt.dollars(d.mac + d.cloud)), cloud sessions \(Fmt.dollars(d.cloud))" : Fmt.dollars(d.mac)
    }
}

// MARK: - Dropdown line

/// Under the weekly card: the week's value and the multiple of the plan, with a way into History.
struct WeekValueLine: View {
    let v: WeekValue
    let plan: Plan
    var openHistory: () -> Void = {}

    var body: some View {
        let worth = (v.elsewhere != nil ? "~" : "") + Fmt.dollars(v.total)
        let times = WeekValueSection.multiple(v.total, plan) + "×"
        let w = Text(worth).fontWeight(.medium).foregroundColor(.primary)
        let x = Text(times).fontWeight(.medium).foregroundColor(.primary)
        HStack(spacing: 6) {
            ViewThatFits(in: .horizontal) {
                Text("Worth ") + w + Text(" so far · ") + x + Text(" your plan")
                w + Text(" · ") + x + Text(" your plan")
            }
            .lineLimit(1)
            .accessibilityLabel("Worth \(worth.replacingOccurrences(of: "~", with: "about ")) so far, \(times) your plan")
            Spacer(minLength: 4)
            Button { openHistory() } label: {
                HStack(spacing: 2) {
                    Text("History")
                    Image(systemName: "chevron.right").font(.system(size: 8, weight: .semibold))
                }
            }
            .buttonStyle(.plain)
            .foregroundStyle(Color.primary)
            .fixedSize()
            .accessibilityLabel("Open History")
        }
        .font(Theme.row)
        .monospacedDigit()
        .foregroundStyle(.secondary)
        .padding(.top, 5)
        .overlay(alignment: .top) { Rectangle().fill(Theme.hairline).frame(height: 0.5) }
    }
}
