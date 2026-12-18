import AppKit
import SwiftUI

/// `ClaudeMeter --render out.png [--dark] [--history | --help-page] [--fixture name]` (flags checked in `Main`):
/// one synchronous pass over
/// the logs (or a made-up state from `Fixtures`), then the popover or History drawn offscreen to a
/// PNG and the menu bar title printed. For checking the UI without screen-recording access. No
/// timers, notifications, or network.
@MainActor
enum Preview {
    /// False if there was nothing to draw, or the picture could not be written.
    @discardableResult
    static func render(to path: String, dark: Bool, history: Bool = false, help: Bool = false,
                       fixture name: String? = nil) -> Bool {
        _ = NSApplication.shared
        // A History fixture is drawn with the plan it is about ("your plan" on its cards): the picker and Value this
        // week read the meter's setting, and said Max over a fixture made for Ultra. The argument domain is never saved.
        if history, let name, let plan = Fixtures.history(name)?.plans.first(where: \.current)?.plan {
            UserDefaults.standard.setVolatileDomain(["plan": plan.rawValue], forName: UserDefaults.argumentDomain)
        }
        let meter = Meter()
        let content: AnyView
        if help {
            // Fixed text, nothing read; drawn whole rather than scrolled, so all of it can be checked.
            content = AnyView(HelpView(scrolls: false))
        } else if let name {
            // A made-up state: no logs read.
            if history {
                guard let h = Fixtures.history(name) else {
                    return fail("unknown History fixture \(name); one of: \(Fixtures.history.joined(separator: ", "))")
                }
                content = AnyView(HistoryView(meter: meter, fixture: h, scrolls: false, signInFixture: Fixtures.historySignIn(name) ?? SignInView()))
            } else {
                guard let f = Fixtures.popover(name) else {
                    return fail("unknown fixture \(name); one of: \(Fixtures.popover.joined(separator: ", "))")
                }
                // The argument domain is never saved, so the real setting is left alone.
                UserDefaults.standard.setVolatileDomain(["weekScope": f.weekScope, "dropdownTab": f.tab],
                                                        forName: UserDefaults.argumentDomain)
                meter.notice = f.notice
                meter.hotkeyNotice = f.hotkeyNotice
                meter.loginError = f.loginError
                print("menu bar: \(f.snapshot.menuTitle)")
                content = AnyView(PopoverView(meter: meter, fixture: Fixtures.withBurnRate(f.snapshot)))
            }
        } else {
            meter.loadOnce()
            print("menu bar: \(meter.snapshot.menuTitle)")
            content = history ? AnyView(HistoryView(meter: meter, scrolls: false)) : AnyView(PopoverView(meter: meter))
        }
        let host = NSHostingView(rootView: content.background(Color(nsColor: .windowBackgroundColor)))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: history || help ? HelpView.width : 340, height: 900),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.contentView = host
        host.setFrameSize(host.fittingSize)
        window.setContentSize(host.fittingSize)
        RunLoop.main.run(until: Date().addingTimeInterval(0.5)) // let SwiftUI lay out and draw

        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return fail("could not draw the view") }
        host.cacheDisplay(in: host.bounds, to: rep)
        guard let png = rep.representation(using: .png, properties: [:]) else { return fail("could not encode the picture") }
        do {
            try png.write(to: URL(fileURLWithPath: path))
        } catch {
            return fail("could not write \(path): \(error.localizedDescription)")
        }
        print("wrote \(path)")
        return true
    }

    /// Why it failed, on stderr: `scripts/render-all.sh` throws stdout away, and would otherwise say only that it failed.
    private static func fail(_ why: String) -> Bool {
        FileHandle.standardError.write(Data((why + "\n").utf8))
        return false
    }
}
