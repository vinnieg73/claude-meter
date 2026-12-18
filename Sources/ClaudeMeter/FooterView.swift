import SwiftUI

/// Where the numbers come from, any problem to report, and the controls.
struct FooterView: View {
    @ObservedObject var meter: Meter
    let s: Snapshot
    var openHistory: () -> Void = {}
    var openHelp: () -> Void = {}
    var openCredits: () -> Void = {}
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// What every figure rests on, once in a tooltip rather than as a permanent line of small print (1.5).
    private static let explainer = "Exact within a minute of activity · ~ = estimated in between"

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            // A failed probe in plain words, and under it when the next try is (`Meter.probeStatus`).
            if let failure = s.probeStatus {
                line(failure, symbol: "exclamationmark.triangle.fill", tint: .primary)
            }
            // Red is for what needs you: Open at login refused. A problem that can wait (notifications blocked, the
            // shortcut taken) is said in primary; what is only information (still reading the logs, no window to
            // sync in) in gray.
            if let message = meter.loginError {
                line(message, symbol: "exclamationmark.circle.fill", tint: .red)
            }
            if let message = meter.notice {
                let information = Meter.isInformation(message)
                line(message, symbol: information ? "info.circle" : "exclamationmark.circle",
                     tint: information ? .secondary : .primary)
            }
            if let message = meter.hotkeyNotice {
                line(message, symbol: "exclamationmark.circle", tint: .primary)
            }
            // What changes (the statusline, calibration) sits quietly in the buttons' row, or on a line of its own
            // over them when it won't fit there.
            if let status {
                ViewThatFits(in: .horizontal) {
                    buttons(status: status)
                    VStack(alignment: .leading, spacing: 4) {
                        line(status, symbol: "dot.radiowaves.left.and.right", tint: .secondary)
                            .help(Self.explainer)
                        buttons(status: nil)
                    }
                }
            } else {
                buttons(status: nil)
            }
        }
    }

    // MARK: Lines

    /// A small symbol and a sentence that wraps beside it, never under it. The symbol's column
    /// starts where the buttons' pills do, and the header's ring.
    private func line(_ text: String, symbol: String, tint: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Image(systemName: symbol)
                .font(Theme.glyph)
                .frame(width: 13)
                .accessibilityHidden(true)
            Text(text).monospacedDigit()
        }
        // 9.5 pt, as in 1.4.
        .font(Theme.axis)
        .foregroundStyle(tint)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.leading, 2)
    }

    /// What changes: the statusline while it speaks, and calibration until the caps are learned. Nil when there is
    /// nothing to say.
    private var status: String? {
        var status: [String] = []
        // Only a live feed is worth a line. The statusline runs only in terminal Claude Code sessions
        // (the desktop app never runs it), so weeks of silence is normal and the probe carries the
        // meter; an old "statusline 18d ago" read like a fault. `Meter` passes only one from the last 6 hours,
        // and `--status` still says when it last spoke.
        if let tap = s.tapSeen { status.append("statusline \(Fmt.ago(tap))") }
        if !s.calibrated { status.append("not calibrated yet") }
        return status.isEmpty ? nil : status.joined(separator: " · ")
    }

    // MARK: Controls

    /// The controls, and `status` (if any) quietly before Quit.
    private func buttons(status: String?) -> some View {
        HStack(spacing: 2) {
            // While a probe runs the arrow becomes a spinner, or, under Reduce Motion, the label says so.
            Button { meter.sync(force: true) } label: {
                FooterLabel(title: s.probing && reduceMotion ? "Syncing…" : "Sync") {
                    if s.probing && !reduceMotion { ProgressView().controlSize(.mini) } else { Image(systemName: "arrow.clockwise") }
                }
            }
            .buttonStyle(FooterButtonStyle(prominent: true))
            .disabled(s.probing)
            .help("Take an exact reading now. " + Self.explainer + ".")
            .accessibilityLabel(s.probing ? "Syncing" : "Sync")

            Button { openHistory() } label: {
                FooterLabel(title: "History") { Image(systemName: "chart.xyaxis.line") }
            }
            .buttonStyle(FooterButtonStyle())

            Menu {
                // The right-click menu's items, labels, symbols and order exactly (App.swift `showMenu`), less Sync,
                // History and Quit, which are buttons here: settings, then actions, then Help, then the version.
                Toggle(isOn: Binding(get: { meter.launchAtLogin }, set: { meter.setLaunchAtLogin($0) })) {
                    Label("Open at login", systemImage: "arrow.up.forward.app")
                }
                // With no 5-hour limit the week is all the menu bar shows.
                if !s.noFiveHourLimit {
                    Toggle(isOn: $meter.showWeeklyInTitle) { Label("Weekly % in menu bar", systemImage: "calendar") }
                }
                Toggle(isOn: $meter.cloudOn) { Label("Cloud sessions", systemImage: "cloud") }
                Toggle(isOn: $meter.notificationsOn) { Label("Notifications", systemImage: "bell") }
                Toggle(isOn: $meter.hotkeyOn) { Label("Shortcut ⌃⌥⌘U", systemImage: "command") }
                Divider()
                Button { meter.testNotification() } label: { Label("Send test notification", systemImage: "bell.badge") }
                Button { openCredits() } label: { Label("API credits…", systemImage: "creditcard") }
                Button {
                    // On the Usage tab, where the sign-in notice says how it is going, as the right-click item does.
                    UserDefaults.standard.set(DropdownTabs.usage, forKey: "dropdownTab")
                    meter.signInAgain()
                } label: { Label("Sign in again…", systemImage: "key") }
                Divider()
                Button { openHelp() } label: { Label("Help…", systemImage: "questionmark.circle") }
                Divider()
                Text("Claude Meter \(Meter.version)")
            } label: {
                FooterLabel(title: nil) { Image(systemName: "gearshape") }
            }
            .menuStyle(.button)
            .buttonStyle(FooterButtonStyle())
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel("Settings")

            Spacer(minLength: 8)

            if let status {
                Text(status)
                    .font(Theme.meta)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.trailing, 4)
                    .help(Self.explainer)
            }

            Button { NSApp.terminate(nil) } label: {
                FooterLabel(title: "Quit") { Image(systemName: "power") }
            }
            .buttonStyle(FooterButtonStyle())
        }
        .padding(.horizontal, 2)
    }
}

/// An icon and a label (or the icon alone) on one line.
private struct FooterLabel<Icon: View>: View {
    let title: String?
    @ViewBuilder var icon: Icon

    var body: some View {
        HStack(spacing: 4) {
            icon
                .font(Theme.meta.weight(.medium))
                .frame(width: 13, height: 13)
                .accessibilityHidden(true)
            if let title { Text(title).font(Theme.row.weight(.medium)) }
        }
    }
}

/// Borderless: a soft pill under Sync, the one action, and under the others once the pointer is over them.
private struct FooterButtonStyle: ButtonStyle {
    var prominent = false

    func makeBody(configuration: Configuration) -> some View {
        Pill(configuration: configuration, prominent: prominent)
    }

    private struct Pill: View {
        let configuration: Configuration
        let prominent: Bool
        @State private var hovering = false
        @Environment(\.isEnabled) private var enabled

        var body: some View {
            let lit = enabled && (hovering || configuration.isPressed)
            configuration.label
                .foregroundStyle(Color.primary.opacity(lit ? 0.95 : enabled ? 0.7 : 0.55))
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(lit ? Color.primary.opacity(prominent ? 0.14 : 0.08) : prominent ? Theme.track : .clear))
                .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .onHover { hovering = $0 }
        }
    }
}
