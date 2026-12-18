import SwiftUI

/// How the same usage would have gone on each plan, and which plan covers it.
struct PlanFitSection: View {
    let h: History
    @Binding var plan: Plan

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                ModuleTitle(symbol: "square.stack.3d.up", title: "Plan fit")
                Spacer(minLength: 8)
                Text("Your plan").font(Theme.row).foregroundStyle(.secondary).accessibilityHidden(true)
                Picker("Your plan", selection: $plan) {
                    ForEach(Plan.allCases) { Text($0.name).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .controlSize(.small)
                // At its natural width a segmented control packs its labels edge to edge.
                .frame(width: 192)
            }
            if !h.plans.isEmpty {
                HStack(alignment: .top, spacing: 8) {
                    ForEach(h.plans) {
                        PlanCard(fit: $0, judged: judged, complete: complete, showWindows: !h.noFiveHourLimit,
                                 windowsMeasured: h.calibrated, paceLabel: h.weekRateIsAverage ? "at your average" : "at this pace")
                    }
                }
            }
            if let verdict {
                VerdictCallout(verdict: verdict)
            }
        }
    }

    /// Whether anything was measured: windows calibrated, or a weekly reading to go by. Without
    /// either, every plan "fits" only because nothing was counted, so no fit is claimed.
    private var judged: Bool { h.calibrated || h.weekNow != nil }
    /// Both measured: the windows (calibrated) and the week. A plan is only said to fit on both; a
    /// problem found on either is still a problem.
    private var complete: Bool { (h.calibrated || h.noFiveHourLimit) && h.weekNow != nil }
    private var pace: String { h.weekRateIsAverage ? "at your average pace" : "at this pace" }

    /// What happened on the current plan, and the smallest plan that would have covered it.
    private var verdict: Verdict? {
        guard let current = h.plans.first(where: \.current) else { return nil }
        // Nothing measured, so every plan "covers" an empty week: say nothing of the sort.
        if !judged { return Verdict(text: "Nothing is measured yet, so no plan can be judged.", tone: .neutral) }
        let tone: Verdict.Tone = current.fits ? .fits : .trouble
        if current.fits, !complete {
            return Verdict(text: "Nothing has gone over on \(current.plan.name) so far, but only one of its two limits has been measured.", tone: .neutral)
        }
        if current.fits {
            // With no 5-hour limit measured, a plan that has one can't be said to have covered it.
            let smaller = h.plans.filter { $0.plan.multiplier < current.plan.multiplier && $0.fits && ($0.peak != nil || !$0.hasFiveHour) }
                .min { $0.plan.multiplier < $1.plan.multiplier }
            if let smaller { return Verdict(text: "\(smaller.plan.name) would have covered this week too.", tone: tone) }
            return Verdict(text: "\(current.plan.name) has covered this week, and this pace stays inside it.", tone: tone)
        }
        var trouble: [String] = []
        if current.capped > 0 { trouble.append("\(current.capped) window\(current.capped == 1 ? "" : "s") capped") }
        if current.weekOver { trouble.append("the weekly limit is already spent") }
        if let out = current.weekRunsOut { trouble.append("the weekly limit runs out \(Fmt.when(out)) \(pace)") }
        var text = "On \(current.plan.name): " + trouble.joined(separator: ", ") + "."
        if let bigger = h.plans.filter({ $0.plan.multiplier > current.plan.multiplier && $0.fits })
            .min(by: { $0.plan.multiplier < $1.plan.multiplier }) {
            text += " \(bigger.plan.name) would have covered it."
        }
        return Verdict(text: text, tone: tone)
    }
}

private extension PlanFit {
    /// Covered the week: never capped, and the weekly limit neither spent nor running out. The
    /// verdict and each card's symbol go by the same rule.
    var fits: Bool { capped == 0 && weekRunsOut == nil && !weekOver }
}

// MARK: - Plan card

/// One plan: its name, whether it covers the week, and the three numbers behind that. The three cards
/// are drawn alike; yours says so in words.
private struct PlanCard: View {
    let fit: PlanFit
    /// False when nothing was measured, so there is no fit to claim.
    let judged: Bool
    /// Both limits measured: only then is a check earned.
    let complete: Bool
    /// False with no 5-hour limit: the plans differ by their week alone, so the window rows go.
    let showWindows: Bool
    /// False before calibration: no window was measured, so "never" capped and "0%" would be claims ("–").
    let windowsMeasured: Bool
    let paceLabel: String

    /// "Fits" or "Doesn't fit", in words where a symbol was (1.4): said only once it is earned.
    private var fitWord: String? {
        guard judged, (complete && (fit.peak != nil || !fit.hasFiveHour)) || !fit.fits else { return nil }
        return fit.fits ? "Fits" : "Doesn't fit"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(fit.plan.name).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                if fit.current {
                    Text("your plan").font(Theme.meta).foregroundStyle(.secondary).lineLimit(1).fixedSize()
                }
                Spacer(minLength: 4)
                if let fitWord {
                    Text(fitWord)
                        .font(Theme.meta.weight(.medium))
                        .foregroundStyle(fit.fits ? Color.secondary : Color.primary)
                        .lineLimit(1).fixedSize()
                }
            }
            .padding(.bottom, 2)
            if showWindows {
                PlanStat(label: "Capped (7 days)", value: capped, warn: windowsMeasured && fit.capped > 0)
                PlanStat(label: "Busiest window", value: busiest, warn: windowsMeasured && (fit.peak ?? 0) >= 100)
            }
            PlanStat(label: "Weekly limit \(paceLabel)", value: weekly, warn: fit.weekOver || fit.weekRunsOut != nil)
        }
        .padding(9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.surface))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 0.5))
        .accessibilityElement(children: .combine)
    }

    private var capped: StatValue {
        guard windowsMeasured else { return StatValue(number: "–", quiet: true) }
        return StatValue(number: fit.capped == 0 ? "never" : "\(fit.capped)×")
    }

    private var busiest: StatValue {
        guard let peak = fit.peak else { return StatValue(number: fit.hasFiveHour ? "not measured" : "no 5-hour limit", quiet: true) }
        guard windowsMeasured else { return StatValue(number: "–", quiet: true) }
        let (number, unit) = StatValue.split(HistoryView.peak(peak))
        return StatValue(number: number, unit: unit)
    }

    private var weekly: StatValue {
        if fit.weekOver { return StatValue(number: "already over") }
        if let out = fit.weekRunsOut { return StatValue(lead: "runs out ", number: Fmt.when(out)) }
        if let atReset = fit.weekAtReset {
            let (number, unit) = StatValue.split(Fmt.pct(atReset))
            return StatValue(lead: "~", number: number, unit: unit, trail: " at reset")
        }
        return StatValue(number: "–", quiet: true)
    }
}

/// A label over its value; the value is heavier where it is a problem.
private struct PlanStat: View {
    let label: String
    let value: StatValue
    var warn = false

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label).font(Theme.meta).foregroundStyle(.secondary).lineLimit(1)
            // No shrink-to-fit: a value scaled down came out a different size from its peers on the other
            // cards. The longest ("runs out Wed 10:10 PM") fits a card's width.
            Text(value.styled(warn: warn))
                .lineLimit(1)
                .accessibilityLabel(value.spoken)
        }
    }
}

/// A card value with its small print split off so the figure leads. The figure and its unit are one size
/// on every card ("58%", "Mon 8:13 PM", "never"); the words around it ("~", "runs out", "at reset") are
/// smaller and gray, and turn primary only where they are the problem ("runs out").
private struct StatValue {
    var lead = ""
    let number: String
    var unit = ""
    var trail = ""
    /// Nothing to show: drawn in the quiet colour.
    var quiet = false

    private static let normal = Font.system(size: 13, weight: .medium, design: .rounded).monospacedDigit()
    private static let strong = Font.system(size: 13, weight: .semibold, design: .rounded).monospacedDigit()
    private static let small = Font.system(size: 11, weight: .medium, design: .rounded).monospacedDigit()

    /// "58%" is ("58", "%"); "100%+" is ("100", "%+").
    static func split(_ text: String) -> (number: String, unit: String) {
        let number = text.prefix { $0.isNumber || $0 == "." || $0 == "-" }
        return (String(number), String(text.dropFirst(number.count)))
    }

    func styled(warn: Bool) -> AttributedString {
        let tint: Color = quiet ? .secondary : .primary
        func piece(_ text: String, _ font: Font, _ color: Color) -> AttributedString {
            var piece = AttributedString(text)
            piece.font = font
            piece.foregroundColor = color
            return piece
        }
        // The "~" steps back; "runs out" is half the message.
        return piece(lead, Self.small, warn ? tint : Color.secondary)
            + piece(number + unit, warn ? Self.strong : Self.normal, tint)
            + piece(trail, Self.small, Color.secondary)
    }

    /// As VoiceOver should read it: "about 70% at reset", not "tilde 70%".
    var spoken: String {
        lead.replacingOccurrences(of: "~", with: "about ") + number + unit + trail
    }
}

// MARK: - Verdict

private struct Verdict {
    enum Tone { case fits, trouble, neutral }
    let text: String
    let tone: Tone
}

/// The answer under the cards, in a plain box, in words alone (1.4 led with a symbol): a problem is
/// set a little heavier, nothing-to-judge in gray.
private struct VerdictCallout: View {
    let verdict: Verdict

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        Text(verdict.text)
            .fixedSize(horizontal: false, vertical: true)
            .font(.system(size: 12, weight: verdict.tone == .trouble ? .medium : .regular))
            .foregroundStyle(verdict.tone == .neutral ? Color.secondary : Color.primary)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(shape.fill(Theme.surface))
            .overlay(shape.strokeBorder(Theme.hairline, lineWidth: 0.5))
    }
}

// MARK: - Footnote

/// What the History estimates rest on: four short labelled lines (1.4 had one dense paragraph). The finer
/// print (Ultra's temporary 5-hour limit, what Other covers) is in Help.
struct HistoryFootnote: View {
    let h: History
    let plan: Plan

    var body: some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 8, verticalSpacing: 3) {
            ForEach(lines, id: \.label) { line in
                GridRow {
                    Text(line.label).fontWeight(.semibold).gridColumnAlignment(.leading)
                    Text(line.text).fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .font(Theme.meta).foregroundStyle(.secondary)
        // In line with what the modules hold, not with their edges.
        .padding(.horizontal, 10)
    }

    private var lines: [(label: String, text: String)] {
        var estimates = "From this Mac's Claude Code logs, your cloud sessions and today's calibration. Chat, the phone and other computers show up only in exact readings"
        estimates += h.exactSince.map { " (logged since \(Fmt.when($0)))." } ?? "."
        return [
            ("Estimates", estimates),
            ("Value", "Cloud sessions are exact; Other is worked out from the weekly %. "
                + "\(plan.name) costs $\(Int(plan.monthlyPrice)) a month (\(WeekValueSection.price(plan.weeklyPrice)) a week)."),
            ("Plan fit", "Your use scaled to Pro 1×, Max 5×, Ultra 10× the week, as claude.com/pricing lists them."),
            ("Models", "A day mostly on a model you rarely use (Fable, say) is priced differently and may read high."),
        ]
    }
}
