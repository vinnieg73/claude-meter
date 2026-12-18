import AppKit
import Combine
import SwiftUI

@main
@MainActor
enum Main {
    static let delegate = AppDelegate()

    static let usage = """
        usage: ClaudeMeter                      run the menu bar app
               ClaudeMeter --status-log         run it, printing the menu bar item's width each time it changes
               ClaudeMeter --status-test        run it, showing sample menu bar titles in turn instead of the real one
               ClaudeMeter --status             print setup and last known state
               ClaudeMeter --render out.png [--dark] [--history | --help-page] [--fixture name]
                                                draw the dropdown (or History, or Help) to a PNG: a made-up state with
                                                --fixture (an unknown name lists them), else the live logs
               ClaudeMeter --render out.png --icons
                                                the menu bar item in every state, light and dark on one sheet
               ClaudeMeter --unregister-login   remove the login item (scripts/uninstall.sh runs this)
               ClaudeMeter --replay             replay this Mac's history through the meter and check it
               ClaudeMeter --cloud-check        read the cloud sessions list once and print it (writes nothing)
               ClaudeMeter --cloud-check --detail [--query "tags=x&k=v" …] [session_id …]
                                                the same list row by row against cloud.json: tags, kinds, what is
                                                missing or booked low; each --query reads one more listing of your own
               ClaudeMeter --credits-check [cost_report.json]
                                                read the Console cost report once (or a saved one) and print it
               ClaudeMeter --extra-check        read the claude.ai usage credits once and print them (saves nothing)
               ClaudeMeter --window-check       print the size the History and Help windows would open at
        """

    /// What each way of running takes beyond its own flag ("" is the menu bar app itself). Anything else given
    /// with it is a mistake, not something to ignore: a flag that silently does nothing reads as one that worked.
    static let options: [String: Set<String>] = [
        "": ["--status-log", "--status-test"],
        "--render": ["--dark", "--history", "--help-page", "--icons", "--fixture"],
        "--cloud-check": ["--detail", "--query"],
        "--status": [], "--window-check": [], "--replay": [], "--credits-check": [], "--extra-check": [],
        "--unregister-login": [],
    ]
    /// Flags whose next word is their value.
    static let valued: Set = ["--render", "--fixture", "--query"]

    /// A build run from its build folder has no bundle, so its settings are its own, empty domain: `--status` and a
    /// live render said "Max" and "api credits: not set" on a Mac whose installed meter is set to Ultra with a
    /// balance typed in (Dec 10's live History picture). For those two the installed app's settings are added
    /// behind this build's own, to read only: nothing is ever written to them from here.
    private static func readInstalledSettings() {
        let installed = "local.vinnie.ClaudeMeter"
        if Bundle.main.bundleIdentifier != installed { UserDefaults.standard.addSuite(named: installed) }
    }

    static func main() {
        let args = CommandLine.arguments
        // A typo shouldn't start a second meter: unknown, incomplete or mixed-up flags print usage, and fail,
        // so a script that mistyped one doesn't take it for a render that worked.
        func misused(_ why: String) -> Never {
            FileHandle.standardError.write(Data("\(why)\n\(usage)\n".utf8))
            exit(2)
        }
        /// The word after `flag`, nil if the flag isn't there; a flag with nothing after it is a mistake.
        func value(_ flag: String) -> String? {
            guard let i = args.firstIndex(of: flag) else { return nil }
            guard i + 1 < args.count, !args[i + 1].hasPrefix("--") else { misused("\(flag) needs a value") }
            return args[i + 1]
        }
        let flags = args.dropFirst().filter { $0.hasPrefix("--") }
        let modes = flags.filter { options[$0] != nil }
        guard modes.count <= 1 else { misused("one at a time: \(modes.joined(separator: ", "))") }
        let mode = modes.first ?? ""
        if let stray = flags.first(where: { $0 != mode && !(options[mode]?.contains($0) ?? false) }) {
            misused(options[stray] == nil && !options.values.contains { $0.contains(stray) } ? "unknown option \(stray)"
                        : "\(stray) doesn't go with \(mode.isEmpty ? "running the app" : mode)")
        }
        for (i, a) in args.enumerated() where valued.contains(a) && (i + 1 == args.count || args[i + 1].hasPrefix("--")) {
            misused("\(a) needs a value")
        }
        // A stray word is a typo too, once any option is given (a bare launch is the app's own; single-dash words
        // are macOS's own settings and left alone). Values, the cost report file and session ids are not stray.
        if !flags.isEmpty {
            for (i, a) in args.enumerated().dropFirst() where !a.hasPrefix("-") {
                let before = args[i - 1]
                if valued.contains(before) || before == "--credits-check" || (mode == "--cloud-check" && a.hasPrefix("session_")) { continue }
                misused("not an option: \(a)")
            }
        }

        switch mode {
        case "--render":
            guard let out = value("--render") else { misused("--render needs a file") }
            let history = args.contains("--history"), help = args.contains("--help-page"), icons = args.contains("--icons")
            if [history, help, icons].filter({ $0 }).count > 1 { misused("--history, --help-page and --icons each draw a different picture: pick one") }
            let fixture = value("--fixture")
            if fixture == nil, !icons, !help { readInstalledSettings() }
            // Said rather than refused: harmless, and scripts pass --fixture everywhere so nothing reads the live logs.
            func note(_ text: String) { FileHandle.standardError.write(Data("note: \(text)\n".utf8)) }
            if icons, fixture != nil || args.contains("--dark") { note("--icons draws made-up states, light and dark, so --fixture and --dark aren't used") }
            if help, fixture != nil { note("--help-page draws fixed text, so --fixture isn't used") }
            if icons { exit(MenuBar.renderIcons(to: out) ? 0 : 1) }
            // A picture that wasn't drawn or written is a failure: scripts go by the exit code.
            exit(Preview.render(to: out, dark: args.contains("--dark"), history: history, help: help, fixture: fixture) ? 0 : 1)
        case "--status":
            readInstalledSettings()
            return Status.print()
        case "--window-check": exit(HistoryChrome.check())
        case "--replay": exit(Replay.run())
        case "--cloud-check":
            guard args.contains("--detail") || args.contains("--query") else { exit(CloudSessions.check()) }
            var queries: [String] = []
            for (i, a) in args.enumerated() where a == "--query" {
                guard i + 1 < args.count, !args[i + 1].hasPrefix("--") else { misused("--query needs a value") }
                queries.append(args[i + 1])
            }
            exit(CloudSessions.detail(queries: queries, ids: args.filter { $0.hasPrefix("session_") }))
        case "--credits-check":
            let i = args.firstIndex(of: "--credits-check")!
            exit(ConsoleCredits.check(sample: i + 1 < args.count && !args[i + 1].hasPrefix("--") ? args[i + 1] : nil))
        case "--extra-check": exit(PlanCredits.check())
        case "--unregister-login": return Status.unregisterLogin()
        default: break
        }

        // Two meters would post every alert twice, probe twice, and overwrite each other's state. One
        // that's quitting (it saves on the way out, for up to 2 seconds) is given 3 to finish, so a quick
        // relaunch doesn't find it still listed and leave no meter at all.
        if let id = Bundle.main.bundleIdentifier {
            func others() -> Bool {
                NSRunningApplication.runningApplications(withBundleIdentifier: id)
                    .contains { $0 != .current && !$0.isTerminated }
            }
            var waited = 0
            while others(), waited < 30 {
                RunLoop.current.run(until: Date().addingTimeInterval(0.1)) // lets the list of running apps refresh
                waited += 1
            }
            if others() { return print("Claude Meter is already running.") }
        }
        AppDelegate.tidyDefaults() // before the delegate's meter reads them
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory) // menu bar only, no Dock icon
        app.delegate = delegate
        app.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSPopoverDelegate {
    private let meter = Meter()
    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    private let popoverState = PopoverState()
    private var subscriptions: Set<AnyCancellable> = []
    private var historyWindow: NSWindow?
    private var helpWindow: NSWindow?
    /// While the API credits dialog is up, so closing the dropdown doesn't hide the app (and the dialog).
    private var editingCredits = false
    private var hotKey: HotKey?
    private var sigterm: DispatchSourceSignal?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = mainMenu()
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.autosaveName = "ClaudeMeter" // so a ⌘-drag to a new spot sticks across relaunches
        statusItem.button?.target = self
        statusItem.button?.action = #selector(clicked)
        statusItem.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])

        popover.behavior = .transient
        popover.delegate = self
        let host = NSHostingController(rootView: PopoverRoot(state: popoverState) {
            PopoverView(meter: self.meter, openHistory: { [weak self] in self?.openHistory() },
                        openHelp: { [weak self] in self?.openHelp() },
                        openCredits: { [weak self] in self?.openCredits() }, capToScreen: true)
        })
        host.sizingOptions = .preferredContentSize // the popover follows the content as sections come and go
        popover.contentViewController = host

        meter.$snapshot.sink { [weak self] in self?.render($0) }.store(in: &subscriptions)
        if statusTest {
            Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { guard let self else { return }; self.render(self.meter.snapshot) }
            }
        }
        meter.$hotkeyOn.sink { [weak self] on in
            guard let self else { return }
            self.hotKey = nil // release the old one first, or the new one can't register the same keys
            if on {
                let key = HotKey { [weak self] in self?.toggle() }
                self.hotKey = key
                if !key.registered { return self.meter.hotkeyNotice = HotKey.takenNotice }
            }
            self.meter.hotkeyNotice = nil
        }.store(in: &subscriptions)
        meter.showSignIn = { [weak self] in self?.showSignIn() }
        meter.start()

        // pkill and logout send SIGTERM, which skips applicationWillTerminate; route it there
        // so the log index is saved.
        signal(SIGTERM, SIG_IGN)
        sigterm = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        sigterm?.setEventHandler { NSApp.terminate(nil) }
        sigterm?.resume()
    }

    func applicationWillTerminate(_ notification: Notification) {
        meter.shutdown()
    }

    /// What the status item last showed, so a snapshot that changes none of it leaves the button alone.
    private var shown: (title: String, pct: Double, level: Level)?

    private func render(_ s: Snapshot) {
        guard let button = statusItem.button else { return }
        var s = s
        if statusTest { s = Self.testSnapshot() }
        let pct = (s.menuPct * 10).rounded() / 10 // finer than the ring can show
        if let shown, shown.title == s.menuTitle, shown.pct == pct, shown.level == s.level { return }
        MenuBar.apply(s, to: button)
        shown = (s.menuTitle, pct, s.level)
        if statusLog {
            let title = s.menuTitle
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { // once the menu bar has laid it out
                let f = button.window?.frame ?? .zero // in screen coordinates
                print(String(format: "%@  button %.1f  fits %.1f  window x %.1f w %.1f  %@", ISO8601DateFormatter().string(from: Date()),
                             button.frame.width, button.fittingSize.width, f.minX, f.width, title))
                fflush(stdout)
            }
        }
    }

    /// `--status-log`: print the item's button and window width each time it changes (to check it fits
    /// its text). `--status-test`: show the preview's titles in turn instead of the real one.
    private let statusLog = CommandLine.arguments.contains("--status-log")
    private let statusTest = CommandLine.arguments.contains("--status-test")
    private static var testIndex = 0
    private static func testSnapshot() -> Snapshot {
        // The clock as the meter writes it (its locale's spacing), not typed in.
        let cap = "cap " + Fmt.periodClock(Calendar.current.date(bySettingHour: 22, minute: 49, second: 0, of: Date()) ?? Date())
        let titles: [(String, Double, Level)] = [
            ("Claude", 0, .normal), ("$0.42 today", 0, .normal), ("8% · 4h52m", 8, .normal),
            ("~62% · 1h05m", 62, .normal), ("31% · " + cap, 31, .warn), ("~94% · " + cap, 94, .critical),
            ("100% · 12m", 100, .critical), ("2h50m wk 41%", 34, .normal), ("1h10m wk ~42%", 78, .warn), ("~100% · " + cap, 100, .critical),
            (Fmt.periodClock(Calendar.current.date(bySettingHour: 22, minute: 49, second: 0, of: Date()) ?? Date()) + " wk ~100%", 100, .critical), ("4h59m wk ~100%", 100, .warn),
        ]
        testIndex += 1
        let t = titles[testIndex % titles.count]
        var s = Snapshot()
        s.menuTitle = t.0
        s.menuPct = t.1
        s.level = t.2
        s.capWarning = MenuBar.isCapTitle(t.0) ? Date() : nil
        return s
    }

    @objc private func clicked() {
        if NSApp.currentEvent?.type == .rightMouseUp { showMenu() } else { toggle() }
    }

    private func toggle() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            meter.refreshNow()
            NSApp.unhide(nil) // closing the dropdown hides the app to hand focus back
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
            NSApp.activate()
        }
    }

    private func showMenu() {
        popover.performClose(nil)
        meter.refreshLaunchAtLogin()
        let menu = NSMenu()
        // The gear menu's items, labels, symbols and order exactly (FooterView), with Sync and History on top and
        // Quit at the bottom, which the dropdown has as buttons: settings, then actions, then Help, then the version.
        // The symbols are all 14 to 17pt wide. The image column is as wide as the widest one, so a
        // wide glyph (a laptop is 22pt) would push every title along.
        menu.addItem(menuItem("Sync now", "arrow.clockwise", #selector(syncNow)))
        menu.addItem(menuItem("History…", "chart.xyaxis.line", #selector(showHistory)))
        menu.addItem(.separator())
        menu.addItem(menuItem("Open at login", "arrow.up.forward.app", #selector(toggleLogin), on: meter.launchAtLogin))
        // With no 5-hour limit the week is all the menu bar shows, so there's nothing to toggle (as in the gear menu).
        if !meter.snapshot.noFiveHourLimit {
            menu.addItem(menuItem("Weekly % in menu bar", "calendar", #selector(toggleWeekly), on: meter.showWeeklyInTitle))
        }
        menu.addItem(menuItem("Cloud sessions", "cloud", #selector(toggleCloud), on: meter.cloudOn))
        menu.addItem(menuItem("Notifications", "bell", #selector(toggleNotifications), on: meter.notificationsOn))
        menu.addItem(menuItem("Shortcut ⌃⌥⌘U", "command", #selector(toggleHotkey), on: meter.hotkeyOn))
        menu.addItem(.separator())
        menu.addItem(menuItem("Send test notification", "bell.badge", #selector(testNotification)))
        menu.addItem(menuItem("API credits…", "creditcard", #selector(showCredits)))
        menu.addItem(menuItem("Sign in again…", "key", #selector(signInAgain)))
        menu.addItem(.separator())
        menu.addItem(menuItem("Help…", "questionmark.circle", #selector(showHelp)))
        menu.addItem(.separator())
        // The version as a label over Quit, not an item that happens to be greyed out.
        menu.addItem(.sectionHeader(title: "Claude Meter \(Meter.version)"))
        // No target: the quit action goes down the responder chain to the application.
        let quit = NSMenuItem(title: "Quit Claude Meter", action: #selector(NSApplication.terminate(_:)),
                              keyEquivalent: "q")
        setSymbol("power", on: quit)
        menu.addItem(quit)
        // A status item shows its menu on click only while it has one; attach it for this click.
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    private func menuItem(_ title: String, _ symbol: String, _ action: Selector, on: Bool? = nil) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        setSymbol(symbol, on: item)
        if let on { item.state = on ? .on : .off }
        return item
    }

    /// A menu item's SF Symbol. Decorative, so it has no description for VoiceOver to read. macOS 27
    /// usually hides item images unless the item asks for them.
    private func setSymbol(_ name: String, on item: NSMenuItem) {
        item.image = NSImage(systemSymbolName: name, accessibilityDescription: nil)
        if #available(macOS 27.0, *) { item.preferredImageVisibility = .visible }
    }

    @objc private func syncNow() { meter.sync(force: true) }
    @objc private func toggleLogin() { meter.setLaunchAtLogin(!meter.launchAtLogin) }
    @objc private func toggleWeekly() { meter.showWeeklyInTitle.toggle() }
    @objc private func toggleCloud() { meter.cloudOn.toggle() }
    @objc private func toggleNotifications() { meter.notificationsOn.toggle() }
    @objc private func testNotification() { meter.testNotification() }
    @objc private func toggleHotkey() { meter.hotkeyOn.toggle() }
    @objc private func showHistory() { openHistory() }
    @objc private func showHelp() { openHelp() }
    @objc private func showCredits() { openCredits() }
    /// Starts Claude Code's sign-in and opens the dropdown, where it says how that is going.
    @objc private func signInAgain() {
        meter.signInAgain()
        showSignIn()
    }

    /// The dropdown on its Usage tab, where the sign-in notice and its button are: for the menu's "Sign in
    /// again…" and a click on a sign-in notification.
    private func showSignIn() {
        UserDefaults.standard.set(DropdownTabs.usage, forKey: "dropdownTab")
        if !popover.isShown { toggle() }
    }

    private func openHistory() {
        popover.performClose(nil)
        if historyWindow == nil {
            historyWindow = HistoryChrome.makeWindow(title: "Claude Meter · History",
                                                     autosave: HistoryChrome.historyAutosave, delegate: self) {
                HistoryView(meter: meter, scrolls: $0, heightChanged: { [weak self] height in
                    MainActor.assumeIsolated {
                        if let window = self?.historyWindow { HistoryChrome.contentHeight(height, of: window) }
                    }
                })
            }
        }
        NSApp.unhide(nil)
        NSApp.activate()
        historyWindow?.makeKeyAndOrderFront(nil)
    }

    private func openHelp() {
        popover.performClose(nil)
        if helpWindow == nil {
            helpWindow = HistoryChrome.makeWindow(title: "Claude Meter · Help", autosave: HistoryChrome.helpAutosave,
                                                  preferredHeight: HelpView.height, delegate: self) {
                HelpView(scrolls: $0, signIn: { [weak self] in self?.meter.signInAgain() })
            }
        }
        NSApp.unhide(nil)
        NSApp.activate()
        helpWindow?.makeKeyAndOrderFront(nil)
    }

    /// The balance dialog, after the dropdown or menu has closed so the dialog takes the keyboard.
    private func openCredits() {
        guard !editingCredits else { return }
        editingCredits = true
        popover.performClose(nil)
        DispatchQueue.main.async { [self] in
            defer {
                editingCredits = false
                // Hand the focus back, as closing the dropdown does.
                if NSApp.isActive, historyWindow?.isVisible != true, helpWindow?.isVisible != true { NSApp.hide(nil) }
            }
            NSApp.unhide(nil)
            NSApp.activate()
            let shown = meter.snapshot.credits.map { $0.expired ? nil : max(0, $0.left) } ?? nil
            switch CreditsEditor.run(current: meter.credits.anchor, shownLeft: shown ?? meter.credits.anchor.map(\.left)) {
            case .save(let a): meter.setCredits(a)
            case .remove: meter.setCredits(nil)
            case .cancel: break
            }
        }
    }

    /// Opened from the shortcut, the meter took the focus from whatever you were in; closing
    /// the dropdown hands it back rather than leaving your keystrokes going nowhere.
    /// The mascots run only while the dropdown is open.
    func popoverWillShow(_ notification: Notification) {
        popoverState.open = true
    }

    func popoverDidClose(_ notification: Notification) {
        popoverState.open = false
        if NSApp.isActive, !editingCredits, historyWindow?.isVisible != true, helpWindow?.isVisible != true { NSApp.hide(nil) }
    }

    /// ⌘W: History or Help when one is in front, else the dropdown.
    @objc private func closeFront() {
        if let window = NSApp.keyWindow, window === historyWindow || window === helpWindow {
            window.performClose(nil)
        } else {
            popover.performClose(nil)
        }
    }

    /// Settings as this version reads them, before anything reads them (`Main.main`, ahead of the `Meter`).
    /// A switch written as text or a number (`defaults write … -string NO`, `-int 2`) is read the way macOS
    /// reads a yes/no and saved as one: `object as? Bool` took "NO" for no value and turned it on. A tab or
    /// plan this version doesn't know is dropped so the default applies: an unknown tab left neither tab picked.
    /// The keys and their meanings are unchanged.
    /// Only what is saved is looked at and rewritten, never a value given for one launch on the command line
    /// (`-hotkey NO`): read through `UserDefaults.standard` that one would have been saved for good.
    static func tidyDefaults() {
        let defaults = UserDefaults.standard
        let saved = defaults.persistentDomain(forName: Bundle.main.bundleIdentifier ?? ProcessInfo.processInfo.processName) ?? [:]
        for key in ["weekScope", "showWeeklyInTitle", "notifications", "hotkey", CloudSessions.settingKey] {
            guard let value = saved[key], !(value is Bool) else { continue }
            defaults.set((value as? NSNumber)?.boolValue ?? (value as? NSString)?.boolValue ?? false, forKey: key)
        }
        if let tab = saved["dropdownTab"], ![DropdownTabs.usage, DropdownTabs.credits].contains(tab as? String ?? "") {
            defaults.removeObject(forKey: "dropdownTab")
        }
        if let plan = saved["plan"], Plan(rawValue: plan as? String ?? "") == nil {
            defaults.removeObject(forKey: "plan")
        }
    }

    /// Never shown (the app has no menu bar of its own), but text fields only get ⌘X ⌘C ⌘V ⌘A ⌘Z
    /// through a main menu's Edit items: without it, the balance couldn't be pasted into the credits dialog.
    /// ⌘W closes History, Help or the dropdown the same way.
    private func mainMenu() -> NSMenu {
        let main = NSMenu()
        let close = NSMenuItem(title: "Close", action: #selector(closeFront), keyEquivalent: "w")
        close.target = self
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        let redo = edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        edit.addItem(.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        let app = NSMenuItem()
        app.submenu = NSMenu(title: "Claude Meter")
        app.submenu?.addItem(close)
        main.addItem(app)
        let item = NSMenuItem()
        item.submenu = edit
        main.addItem(item)
        return main
    }

    /// Dropped on close, so its view stops recomputing history every tick.
    func windowWillClose(_ notification: Notification) {
        if (notification.object as? NSWindow) === historyWindow { historyWindow = nil }
        if (notification.object as? NSWindow) === helpWindow { helpWindow = nil }
    }
}
