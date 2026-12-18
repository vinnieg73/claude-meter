import Charts
import SwiftUI

/// Today's spend by project and cloud session, or each one's share of the weekly limit, and the last 7 days.
struct UsageSection: View {
    let s: Snapshot
    @AppStorage("weekScope") private var weekScope = false

    var body: some View {
        let week = weekScope && !s.weekShares.isEmpty
        VStack(alignment: .leading, spacing: 5) {
            header(week: week)

            // Left out when there is nothing to list (a fresh day), so the empty stack doesn't
            // leave a double gap between the header and the chart.
            if week || !s.projects.isEmpty {
                VStack(spacing: 2) {
                    if week { weekRows } else { todayRows }
                }
            }

            if s.models.count > 1 {
                Text(s.models.prefix(3).map { "\($0.id) \(Fmt.dollars($0.cost))" }.joined(separator: " · "))
                    .font(Theme.meta).monospacedDigit().foregroundStyle(.secondary).lineLimit(1)
            }

            DailyChart(daily: s.daily)
        }
    }

    // MARK: Header

    /// "Today", or "Today  This week" as words to pick from while there is a weekly split, and the summary on the
    /// right, on the title's baseline. One family in both states (1.5): the same words, size and place, so the
    /// module doesn't jump when the weekly split comes or goes; the picked one sits on a soft pill.
    private func header(week: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if s.weekShares.isEmpty {
                Text("Today").font(Theme.title)
                    .accessibilityAddTraits(.isHeader)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    scope("Today", week: false, on: !week, lead: 4)
                    scope("This week", week: true, on: week)
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Time range")
            }
            Spacer(minLength: 6)
            summary(week: week)
                .font(Theme.meta).monospacedDigit().foregroundStyle(.secondary)
                .lineLimit(1).minimumScaleFactor(0.85)
        }
    }

    /// One of the two ranges: a title-sized word, gray until picked. The pill is drawn outside the word's
    /// frame, so the words sit exactly where the plain "Today" title does; `lead` keeps the first word's pill
    /// clear of the module's edge.
    private func scope(_ title: String, week: Bool, on: Bool, lead: CGFloat = 5) -> some View {
        Button { weekScope = week } label: {
            Text(title)
                .font(Theme.title)
                .foregroundStyle(on ? Color.primary : Color.secondary)
                .background {
                    if on {
                        Capsule().fill(Theme.track).padding(.leading, -lead).padding(.trailing, -5).padding(.vertical, -2)
                    }
                }
                .contentShape(Rectangle().inset(by: -3))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? [.isSelected] : [])
    }

    @ViewBuilder
    private func summary(week: Bool) -> some View {
        if week {
            let logged = s.weekShares.filter { !$0.cloud }.reduce(0) { $0 + $1.pct }
            let cloud = s.weekShares.filter(\.cloud).reduce(0) { $0 + $1.pct }
            if cloud >= 0.5 {
                Text("\(Fmt.pct(logged)) this Mac · \(Fmt.pct(cloud)) cloud")
            } else {
                Text("\(Fmt.pct(logged)) of weekly limit from this Mac")
            }
        } else if s.cloudGap != nil {
            // The sessions list isn't answering (1.4): today's total may be missing cloud sessions, and says so
            // rather than reading as the whole day.
            let mac = Fmt.dollars(max(0, s.todayCost - s.todayCloud))
            ViewThatFits(in: .horizontal) {
                if s.todayCloud >= 0.005 {
                    Text("\(Fmt.dollars(s.todayCost)) · cloud not read since \(Fmt.when(s.cloudGap ?? Date()))")
                }
                Text("\(mac) this Mac · cloud not read")
                Text("\(mac) · cloud not read")
            }
            .help("Cloud sessions haven't been read since \(Fmt.when(s.cloudGap ?? Date())), so today counts this Mac"
                  + (s.todayCloud >= 0.005 ? " and the cloud sessions up to then (\(Fmt.dollars(s.todayCloud)))." : " alone."))
        } else if s.todayCloud >= 0.005 {
            // Cloud sessions spent today too (1.3): the total is both, split out where it fits. The tokens and
            // the cache are this Mac's alone, so they move to the tooltip.
            let mac = Fmt.dollars(max(0, s.todayCost - s.todayCloud)), cloud = Fmt.dollars(s.todayCloud)
            let hit = s.cacheHit.map { ", cache \(Fmt.pct($0 * 100))" } ?? ""
            ViewThatFits(in: .horizontal) {
                Text("\(Fmt.dollars(s.todayCost)) · \(mac) this Mac · \(cloud) cloud")
                Text("\(Fmt.dollars(s.todayCost)) · \(Self.short(s.todayCost - s.todayCloud)) Mac + \(Self.short(s.todayCloud)) cloud")
                Text("\(Fmt.dollars(s.todayCost)) · this Mac + cloud")
            }
            .help("Today at pay-as-you-go prices. This Mac's Claude Code: \(mac), \(Fmt.tokens(s.todayTokens)) tokens\(hit). "
                  + "Cloud sessions (project threads and claude.ai/code): \(cloud), exact, from Anthropic's sessions list.")
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(Fmt.dollars(s.todayCost)) today: \(mac) this Mac, \(cloud) cloud sessions")
        } else {
            let hit = s.cacheHit.map { " · cache \(Fmt.pct($0 * 100))" } ?? ""
            Text("\(Fmt.dollars(s.todayCost)) · \(Fmt.tokens(s.todayTokens)) tok\(hit)")
                .help("API-list-price equivalent of today's Claude Code usage on this Mac.")
        }
    }

    /// "$52", or "$3.10" under ten dollars: a part of today's total, where the whole figures won't fit beside the picker.
    private static func short(_ v: Double) -> String {
        v >= 9.995 && v < 999.5 ? String(format: "$%.0f", v) : Fmt.dollars(max(0, v))
    }

    // MARK: Rows

    /// Each project's share of today, as a bar under its row, and each cloud session title's ("Cloud: …", the
    /// darker bar This week gives it).
    @ViewBuilder
    private var todayRows: some View {
        let top = max(s.projects.first?.cost ?? 1, 0.01)
        ForEach(s.projects.prefix(4)) { row in
            BarRow(name: row.id, value: Fmt.dollars(row.cost), fraction: row.cost / top, strong: row.cloud)
                .accessibilityElement(children: .combine)
        }
    }

    /// Each project, and each cloud session title ("Cloud: …", a darker bar: exact, but not this Mac's), as
    /// a share of the weekly limit (its spend alongside), and what neither accounts for.
    @ViewBuilder
    private var weekRows: some View {
        let top = max(s.weekShares.first?.pct ?? 1, 0.01)
        ForEach(s.weekShares.prefix(4)) { share in
            BarRow(name: share.id, value: Fmt.pct(share.pct), detail: Fmt.dollars(share.cost),
                   fraction: share.pct / top, strong: share.cloud)
                .accessibilityElement(children: .combine)
        }
        if let elsewhere = s.weekElsewhere {
            // No bar, and quieter than the projects: this part is an estimate, from neither this Mac nor the
            // cloud sessions list. The empty detail keeps its % in the projects' column.
            BarRow(name: "Other (chat, phone, other computers)", value: Fmt.pct(elsewhere), detail: "", fraction: 0, bar: false)
                .foregroundStyle(.secondary)
                .accessibilityElement(children: .combine)
        }
    }
}

/// Spend per day for the last 7 days (this Mac and the cloud sessions together), today marked: its bar
/// darker and its day's letter in primary.
struct DailyChart: View {
    let daily: [DayBar]

    var body: some View {
        let tallest = daily.map(\.cost).max() ?? 0
        let top = Self.scaleTop(for: tallest)
        Chart(daily) { bar in
            let isToday = Calendar.current.isDateInToday(bar.day)
            BarMark(x: .value("Day", bar.day, unit: .day), y: .value("Cost", bar.cost), width: .ratio(0.6))
                // Rounded at the top only: the bottom sits on the baseline.
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: 3, topTrailingRadius: 3, style: .continuous))
                .foregroundStyle(Color.primary.opacity(isToday ? 0.62 : 0.2))
                // The accent says "today" to the eye; say it to VoiceOver too.
                .accessibilityLabel(isToday ? "Today" : bar.day.formatted(.dateTime.weekday(.wide)))
                .accessibilityValue(Fmt.dollars(bar.cost) + (bar.cloud >= 0.005 ? ", \(Fmt.dollars(bar.cloud)) of it cloud sessions" : ""))
        }
        .chartYScale(domain: 0...top)
        .chartXAxis {
            AxisMarks(values: .stride(by: .day)) { value in
                let isToday = value.as(Date.self).map { Calendar.current.isDateInToday($0) } ?? false
                // Centered in the day's slot, which is where its bar is.
                AxisValueLabel(format: .dateTime.weekday(.narrow), centered: true)
                    .font(isToday ? Theme.axis.weight(.semibold) : Theme.axis)
                    .foregroundStyle(isToday ? Color.primary : Color.secondary)
            }
        }
        .chartYAxis {
            // Gridlines at the bottom, middle and top; only the top says what it is, level with its line.
            AxisMarks(position: .trailing, values: [0, top / 2, top]) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                    // The baseline and the labelled top line a step darker than the middle one.
                    .foregroundStyle(value.as(Double.self) == top / 2 ? Theme.track : Theme.quiet)
                if tallest > 0, value.as(Double.self) == top {
                    AxisValueLabel(anchor: .leading, horizontalSpacing: 4) { Text(Self.label(top)).monospacedDigit() }
                        .font(Theme.axis)
                        .foregroundStyle(Color.secondary)
                }
            }
        }
        .frame(height: 46)
        .padding(.top, 4)
        .accessibilityLabel("Spend per day, last 7 days")
    }

    /// The first round figure (1, 1.5, 2, 2.5, 3, 4, 5, 6 or 8 times a power of ten) at or above
    /// the tallest day, so the top gridline reads cleanly and the bars still fill most of the plot.
    private static func scaleTop(for tallest: Double) -> Double {
        let tallest = max(tallest, 0.01)
        let magnitude = pow(10, floor(log10(tallest)))
        let steps: [Double] = [1, 1.5, 2, 2.5, 3, 4, 5, 6, 8, 10]
        return (steps.first { $0 * magnitude >= tallest * 0.9999 } ?? 10) * magnitude
    }

    /// "$400", "$15k", "$0.50": a dollar figure without the cents or ".0" it would carry in the list.
    private static func label(_ value: Double) -> String {
        if value >= 1000 { return String(format: "$%gk", value / 1000) }
        return value == value.rounded() ? "$\(Int(value))" : Fmt.dollars(value)
    }
}
