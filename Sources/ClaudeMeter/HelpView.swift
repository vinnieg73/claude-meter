import SwiftUI

/// The Help window: what everything in the meter means, in plain words. Gray like the app: each section has
/// its symbol, and colour is kept for the samples that show a real state (the orange cap title, the red title
/// at 90%, the mascots). The samples are drawn with the app's own pieces (chips, the ring, the cap title), so a
/// reader can match them to what they see.
///
/// The order follows the meter from the menu bar down the dropdown, then History, then the menus and where the
/// numbers come from. "Quick answers" at the top answers the questions a glance raises ("what does the ~ mean"),
/// and the contents row jumps to a section. Each section is its own property and `Topic`, so a new one slots in.
struct HelpView: View {
    /// False for `--render`: drawn whole rather than in a scroll view, so all of it can be checked.
    var scrolls = true
    /// The "Sign in again" button in the sign-in section: starts Claude Code's sign-in (nil in a render).
    var signIn: (() -> Void)? = nil

    static let width: CGFloat = 560
    /// How tall the window first opens; it scrolls the rest and can be dragged taller.
    static let height: CGFloat = 640
    private static let edge: CGFloat = 16
    private static let gap: CGFloat = 12

    var body: some View {
        if scrolls {
            ScrollViewReader { proxy in
                ScrollView {
                    content { topic in
                        withAnimation(.easeInOut(duration: 0.25)) { proxy.scrollTo(topic, anchor: .top) }
                    }
                }
            }
            .frame(width: Self.width)
        } else {
            content(jump: nil)
        }
    }

    private func content(jump: ((Topic) -> Void)?) -> some View {
        VStack(alignment: .leading, spacing: Self.gap) {
            HelpHeader()
            quickAnswers
            Contents(jump: jump)
            menuBar.id(Topic.menuBar)
            top.id(Topic.top)
            fiveHour.id(Topic.fiveHour)
            weekly.id(Topic.weekly)
            fable.id(Topic.fable)
            accuracy.id(Topic.accuracy)
            burning.id(Topic.burning)
            cold.id(Topic.cold)
            usage.id(Topic.usage)
            footer.id(Topic.footer)
            usageCredits.id(Topic.usageCredits)
            credits.id(Topic.credits)
            history.id(Topic.history)
            value.id(Topic.value)
            notifications.id(Topic.notifications)
            controls.id(Topic.controls)
            signInSection.id(Topic.signIn)
            sources.id(Topic.sources)
        }
        .padding(Self.edge)
        .frame(width: Self.width)
    }

    // MARK: Quick answers

    private var quickAnswers: some View {
        HelpSection(symbol: "questionmark.circle", title: "Quick answers") {
            Sample { MenuTitleSample(text: "~23% · 18m", fill: 0.23) } says: {
                Para("A ~ means an estimate. No ~ means exact: Anthropic's own number, with next to nothing used since.")
            }
            Sample { MenuTitleSample(text: "31% · cap 10:49 AM", fill: 0.31, tint: Theme.warnText) } says: {
                Para("Orange: at this pace you'll hit the limit at 10:49 AM, before it resets.")
            }
            Sample { MenuTitleSample(text: "92% · 1h05m", fill: 0.92, tint: .red) } says: {
                Para("Red: 90% or more of a limit is used. A red notice at the top of the meter means Claude Code is signed out.")
            }
            Sample {
                VStack(alignment: .leading, spacing: 3) {
                    Chip(text: "exact · 2m ago")
                    Chip(text: "est. ±1.0 · 3m ago")
                }
            } says: {
                Para("How sure a number is: exact, or an estimate that is usually within 1 point (est. is short for estimate).")
            }
            Sample { Text("—").font(.system(size: 17, weight: .semibold, design: .rounded)) } says: {
                Para("No number: Claude Code is signed out, so there's nothing to read.")
            }
            Sample { DialGauge(fraction: 0.4, radius: 11) } says: {
                Para("The dial on Burning now: how fast you're using Claude right now. Full means as busy as your busiest 15 minutes of the last 7 days.")
            }
            Sample { WarnMark() } says: {
                Para("Next to a session: it is using your limit very fast (a runaway). At the bottom of the meter: exact readings aren't coming in, and the line says why.")
            }
            Sample {
                HStack(spacing: 4) {
                    Chip(text: "cold in 6m")
                    Text("then +$1.00").font(Theme.row).monospacedDigit()
                }
                .fixedSize()
            } says: {
                Para("In 6 minutes Claude forgets that session's saved work. Its next message then costs about $1.00 more.")
            }
            Sample { Term("$4.12") } says: {
                Para("Dollars are what your use would cost at Anthropic's pay-as-you-go prices. A way to compare, not a bill.")
            }
            Sample { Term("Other") } says: {
                Para("Use the meter can't see by itself: claude.ai chat, the phone, other computers.")
            }
            Sample { Term("not calibrated yet") } says: {
                Para("The meter hasn't yet learned how much use makes 1% of your limit. One exact reading teaches it.")
            }
            Sample { Term("Tries again at 11:26 PM") } says: {
                Para("The probe is the tiny check that gets an exact reading from Anthropic. It didn't work; the line above this one says why, and what to do if there is something to do.")
            }
            Sample { Term("statusline 4m ago") } says: {
                Para("An exact reading also came from a Claude Code session in Terminal, 4 minutes ago.")
            }
        }
    }

    // MARK: Sections

    private var menuBar: some View {
        HelpSection(symbol: Topic.menuBar.symbol, title: Topic.menuBar.title) {
            Sample { MenuTitleSample(text: "23% · 18m", fill: 0.23) } says: {
                Para("You've used 23% of your 5-hour limit. It resets in 18 minutes. The ring fills up as you use more.")
            }
            Sample { MenuTitleSample(text: "~23% · 18m", fill: 0.23) } says: {
                Para("The ~ means the number is an estimate, or an old reading while Claude Code is signed out. No ~ means it's exact.")
            }
            Sample { MenuTitleSample(text: "31% · cap 10:49 AM", fill: 0.31, tint: Theme.warnText) } says: {
                Para("Orange with a time: at your current pace you'll hit the limit at 10:49 AM, before it resets. You get one notification 30 minutes before. When the title is too long to fit, the word \"cap\" is left out; it stays orange.")
            }
            Sample { MenuTitleSample(text: "2h50m wk 41%", fill: 0.23) } says: {
                Para("With Weekly % in menu bar on: the ring shows your 5-hour %, then the time to its reset and your weekly %.")
            }
            Sample { MenuTitleSample(text: "41% · 3d4h", fill: 0.41) } says: {
                Para("With no 5-hour limit (Ultra, once Anthropic verifies the account): the ring and the number are your weekly %, then the time to its reset. If your pace would use it up first, the time that happens: \"Sun 9:40 AM\" (with \"cap\" in front when it fits).")
            }
            Para("The title stays plain until 90%, then turns red (the weekly % counts too when it's in the title). Orange is only for the warning above. Before the meter has any limit to show, the title is today's spend (\"$0.42 today\"). Click it to open the meter. Right-click it for the menu.",
                 secondary: true)
        }
    }

    private var top: some View {
        HelpSection(symbol: Topic.top.symbol, title: Topic.top.title) {
            Bullets([
                "\"Claude usage\" with a ring: the same ring as the menu bar. It turns orange with the cap warning.",
                "The mascots and \"3 working\": one mascot for each session in Burning now (five at most, then \"+2\"). The count is all of them.",
                "Two tabs. Usage has the limits, the sessions and the spend. Credits has the two credit cards. The meter opens on the tab you left it on.",
                "Each tab says its headline: \"Usage · 62%\" is the number in the menu bar (with ~ when it's an estimate; blank while idle or signed out). \"Credits · $107 left\" is your API credit balance. In red it says \"out Nov 11\" when, at this pace, the credits run out before they expire, or \"used up\" when they're gone; \"expired\" after the expiry day.",
                "Above the cards, a note about Claude Code's sign-in when it is about to end or has ended (see Claude Code's sign-in).",
                "\"Cloud sessions not read since 3:20 PM\": Anthropic's list of your cloud sessions hasn't answered for half an hour (offline, or an error). The dollars since then are this Mac's only; they catch up at the next read. While signed out, the sign-in note says this instead.",
            ])
        }
    }

    private var fiveHour: some View {
        HelpSection(symbol: Topic.fiveHour.symbol, title: Topic.fiveHour.title) {
            Para("Claude limits how much you can use in any 5 hours. The window starts with your first message and resets 5 hours later.")
            Bullets([
                "The big number is how much of it you've used. \"Resets 3:50 PM\" and \"in 2h50m\" say when it starts over.",
                "The chart shows how it climbed. The dashed line across the top is the limit (100%). The short dashed line at the end is where you'll go at this pace.",
                "The line underneath: \"At this pace\" on the left, then \"~64% by reset\", or \"capped at 10:23 PM\" when you'd hit the limit first. \"Measuring pace…\" for the first 20 minutes of a window. \"At the cap until 3:00 PM\" once you've hit it.",
                "\"Idle\" means no window is open. Your next message starts one.",
                "Before the first reading: \"Reading Claude Code logs…\" while it reads this Mac's records, then \"No limit reading yet\", or \"Waiting for a 5-hour reading\" when one comes with your next message.",
                "From 70%, while extra usage is off (see Usage credits), the card adds: \"Extra usage is off, so you'll stop at this limit.\"",
                "Ultra has no 5-hour limit once Anthropic verifies the account (it does that by itself). The meter sees that in Anthropic's usage report and drops this card, its alerts and its windows in History. The weekly card then leads, and Burning now's %/hr is of the week. If the limit comes back, so does the card.",
            ])
        }
    }

    private var weekly: some View {
        HelpSection(symbol: Topic.weekly.symbol, title: Topic.weekly.title) {
            Para("A second, bigger limit that covers 7 days. Same card, with a bar instead of the chart. The lighter part past the bar's end is where you'll be at the reset at your usual pace.")
            Bullets([
                "\"7-day pace\" on the left, then where your usual pace lands by the reset (\"~78% at reset\"), then where today's would (\"today's: ~70%\"). With less than 3 days of readings it says \"Week's pace\", from this week alone. A week less than a day old shows only the first.",
                "\"Budget\" on the left, then how much you can use per day and still last until the reset (\"~18%/day to the reset\"), then what you normally use (\"7-day average 11%/day\"). It turns bolder when you use more than that.",
                "Some weeks also show a separate limit per model, in rows underneath (\"Weekly · Opus 88%\"). \"as of 3h00m ago\" means that row's reading is old.",
                "\"Share by app: Code 86% · Chat 8% · Cowork 4% · Duet 2%\" is Anthropic's own split of this week's use by app: Claude Code anywhere, claude.ai chat (web, desktop and phone), Cowork and Claude Duet. The weekly % already counts all of them; this says where it went. Read every 15 minutes.",
                "\"Worth $540 so far · 11.7× your plan\" is what this week's use would have cost at pay-as-you-go prices, and how many times your plan's weekly price that is. A ~ before the amount means part of it is an estimate (Other, see Value this week). Click History on that line for the details.",
            ])
        }
    }

    private var fable: some View {
        HelpSection(symbol: Topic.fable.symbol, title: Topic.fable.title) {
            Para("Max and Ultra have a separate weekly limit just for Fable, Anthropic's most capable model. This card is that limit: how much of it you've used, when it resets, and how fresh the reading is. It only climbs when you use Fable, on any device.")
            Bullets([
                "The number and the bar are the Fable limit itself, straight from Anthropic. Gray like the other cards; red from 90%.",
                "\"This Mac + cloud\" on the left, then \"~3% of the week ($39.40)\": Fable's part of your overall limits how much of the week (and of the 5-hour window, on a plan with one) went to Fable, and what that use would cost at pay-as-you-go prices. It counts this Mac and your cloud sessions on Fable. Each share has its own row. With Cloud sessions off, or while the cloud list isn't answering, the label is \"This Mac\" and it counts this Mac alone.",
                "In Burning now, a session on Fable has the pink Fable mascot.",
            ])
            Para("The reading comes from Claude Code's usage report (the numbers /usage shows), which costs nothing and never starts a 5-hour window: every 5 minutes while Fable is in use here (or, on a plan with a 5-hour limit, no window is open), every 30 otherwise, and on Sync. You get a notification at 80% and 95% of the Fable limit, once each per week.",
                 secondary: true)
            Para("Before the first reading the card says \"Waiting for a Fable reading.\" If your plan has no separate Fable limit, the card says so, and Fable simply counts toward the limits above.",
                 secondary: true)
        }
    }

    private var accuracy: some View {
        HelpSection(symbol: Topic.accuracy.symbol, title: Topic.accuracy.title) {
            Sample { Chip(text: "exact · 2m ago") } says: {
                Para("Anthropic's own number, read 2 minutes ago, with next to nothing used since.")
            }
            Sample { Chip(text: "est. ±1.0 · 3m ago") } says: {
                Para("An estimate (est.): the last reading, 3 minutes ago, plus what you've used since. It's usually within about 1 point of the real number. The meter keeps checking its guesses against exact readings to work this out.")
            }
            Para("Hover over the chip to see what the estimate is based on.", secondary: true)
        }
    }

    private var burning: some View {
        HelpSection(symbol: Topic.burning.symbol, title: Topic.burning.title) {
            BurnHeader(r: BurnRate(perHour: 24.82, cloudPerHour: 20.70, macTokensPerMinute: 185_000, pctPerHour: 0.9,
                                   peakPerHour: 212, cloud: .counted), window: "5-hour window")
                .padding(.vertical, 2)
            Bullets([
                "Always on the Usage tab. The needle is your use over the last 15 minutes, in pay-as-you-go dollars an hour, this Mac and cloud sessions together. Full is your busiest 15 minutes of the last 7 days (at least $20 an hour); hover for the figure.",
                "The line under the title says where it comes from. \"185k tok/min this Mac\" is this Mac's tokens a minute (tokens are the pieces of text Claude reads and writes). \"$20.70/hr cloud\" is your cloud sessions: Anthropic gives their dollars, not their tokens. So the needle goes by dollars, which counts both.",
                "On the right, the total for those 15 minutes. It can be a few cents more than the rows: sessions under 50¢ an hour have no row.",
                "Other words: \"Nothing in the last 15 minutes\" (needle at rest), \"this Mac quiet\" (only the cloud is busy), \"cloud not read\" (the cloud list isn't answering, or you're signed out, so it's this Mac alone). With Cloud sessions off it's this Mac alone too.",
            ])
            Para("Under it, sessions that used Claude in the last 15 minutes at 50¢ an hour or more, by name: the busiest four, runaways first. The thin bar under a row is its share. Hover a row for its whole name and the model it runs on.")
            BurnSample()
                .padding(.vertical, 2)
            Bullets([
                "$4.12/hr is how fast it's using your limit, in pay-as-you-go dollars; +2.5%/hr is how much of your 5-hour limit that is per hour (of the week, with no 5-hour limit).",
                "\"Started 1:05 PM\" under a name: two sessions share that name (two threads in one folder, say), so each says when it started. \"Last ran 18m ago\" when the start is too old to know.",
                "\"Cloud session\" under a name: a project thread or claude.ai/code session whose cost went up in the last 15 minutes. It can show up to 5 minutes late, and never in Going cold or as a runaway.",
            ])
            Sample {
                HStack(spacing: 4) {
                    ForEach(Array([ModelFamily.opus, .sonnet, .haiku, .fable].enumerated()), id: \.offset) { _, f in
                        Mascot(pose: .run, color: f.full)
                    }
                    Mascot(pose: .asleep, color: ModelFamily.opus.muted)
                }
            } says: {
                Para("A mascot in the session's model colour: purple Opus, orange Sonnet, teal Haiku, pink Fable, yellow for any other. Bobbing means working; eyes shut means going cold. Helpers on another model don't change it.")
            }
            Callout(symbol: "exclamationmark.triangle.fill") {
                Para("A ⚠ means a runaway: one session used 20% or more of your 5-hour limit in 30 minutes (5% or more of the week, with no 5-hour limit). It's usually a loop or a big job running while you're away. You get one notification. The row keeps its ⚠, at the top, while its last 30 minutes still add up to that much, even if it has gone quiet.")
            }
        }
    }

    private var cold: some View {
        HelpSection(symbol: Topic.cold.symbol, title: Topic.cold.title) {
            Para("Claude keeps a conversation's earlier work saved for about an hour after your last message. After that it goes cold: the next message has to send the whole conversation again, which uses more of your limit.")
            Sample {
                HStack(spacing: 4) {
                    Chip(text: "cold in 6m")
                    Text("then").font(Theme.row).foregroundStyle(.secondary)
                    Text("+$1.00").font(Theme.row).monospacedDigit()
                }
                .fixedSize()
            } says: {
                Para("This session goes cold in 6 minutes. After that, its next message uses about $1.00 more of your limit (at pay-as-you-go prices) than it would now. The % after it, \"(+0.6% of 5h)\", is the same in points of your limit.")
            }
            Para("A session shows up here after 15 minutes without a message, and only if going cold would add 50¢ or more. The three that go cold soonest show. A session that saves its work for only 5 minutes is already cold by then, so it never shows up.",
                 secondary: true)
            Callout(symbol: "lightbulb.fill") {
                Para("Still need that session? Send it something before the countdown ends.")
            }
        }
    }

    private var usage: some View {
        HelpSection(symbol: Topic.usage.symbol, title: Topic.usage.title) {
            Bullets([
                "With a weekly split the title reads \"Today  This week\": click a word to switch; the picked one sits on a soft pill.",
                "Today: what you've used today in pay-as-you-go dollars, by project on this Mac and by cloud session (\"Cloud: …\", by its title). The top line is the total, this Mac plus cloud; hover over it for each part. With no cloud use today (or Cloud sessions off) it is this Mac alone, with its tokens (the pieces of text Claude reads and writes) and how much was reused from saved work (\"cache\").",
                "The line of models under the rows counts this Mac and the cloud too.",
                "This week: each project's and cloud session's share of your weekly limit. The thin bar under each row is its share; a cloud session's is darker. \"Other\" is use neither this Mac nor the cloud list accounts for: claude.ai chat, the phone, other computers.",
                "The small chart shows each of the last 7 days, this Mac and cloud sessions together. Today's bar is darker and its letter bold.",
                "\"cloud not read\" on Today's top line means Anthropic's list of your cloud sessions hasn't answered for half an hour or more (offline, an error, signed out). The dollars since then are this Mac's only; they catch up at the next read.",
            ])
        }
    }

    private var footer: some View {
        HelpSection(symbol: Topic.footer.symbol, title: Topic.footer.title) {
            Bullets([
                "Hover over Sync for how readings work: while you use Claude, an exact reading comes about once a minute, and the meter estimates in between (that's the ~).",
                "Beside the buttons, only when there's something to say: \"statusline 4m ago\", an exact reading also came from a Claude Code session in Terminal (the desktop app doesn't send these); \"not calibrated yet\", the meter hasn't yet learned how much use makes 1% of your limit.",
                "A line with ⚠, such as \"Claude Code wasn't found on this Mac. Install it, then press Sync.\", and under it \"Tries again at 11:26 PM.\": exact readings aren't coming in, and it says why and what to do. Everything is estimated until one does. A sign-out isn't said here; it has its own red note at the top.",
                "Other notes show here too, in words: notifications blocked, the shortcut taken by another app, still reading the logs, no 5-hour window open to sync, or Open at login waiting for your OK in System Settings (that one in red).",
                "If a saved file was damaged, a note at launch says so. The meter goes back to its own copy, at most a day old, instead of starting over, and keeps the damaged file rather than deleting it.",
                "The buttons: Sync, History, the gear (settings and Help) and Quit.",
            ])
        }
    }

    private var usageCredits: some View {
        HelpSection(symbol: Topic.usageCredits.symbol, title: Topic.usageCredits.title) {
            Para("Extra usage on your Claude plan (claude.ai › Settings › Usage): once you hit a limit, extra usage keeps you going and is paid from usage credits, up to a monthly limit you set. The card, on the Credits tab, shows this month's extra usage against that limit, and your prepaid balance. It appears once extra usage has ever been turned on, or you have a prepaid balance.")
            Bullets([
                "\"$12.40 of $40.00 this month\" is extra usage spent this month against your monthly limit; \"balance\" is the prepaid credits left.",
                "Red when the monthly limit is reached: extra usage is off until it resets or you raise the limit on claude.ai.",
                "While extra usage is off, the 5-hour and weekly cards say so from 70%: the plan's limit is then a hard stop.",
            ])
            Para("Read every 15 minutes with Claude Code's sign-in on this Mac, the way /usage reads it. Nothing to set up.", secondary: true)
        }
    }

    private var credits: some View {
        HelpSection(symbol: Topic.credits.symbol, title: Topic.credits.title) {
            Para("The prepaid credits in your Anthropic Console (platform.claude.com) that pay for API calls made with an API key, such as a tool's own research runs. They are separate from your plan's limits. The card is on the Credits tab once you type a balance in: Set up on that tab, API credits… in the gear menu, or a right-click on the menu bar.")
            Bullets([
                "\"Typed in\": copy the total left from the Console's Billing page, and if you like the grant's size and the day it expires. Anthropic has no way for an app to read the balance itself, so this number is the starting point.",
                "\"Console\": with a Console key in your keychain, the meter reads Anthropic's cost report every 15 minutes (real billed spend, about 5 minutes behind) and takes it off the balance you typed. The line under it is the pace over the last 7 days.",
                "Red only when, at that pace, the credits run out before they expire, or are used up.",
                "When new credits land, type the new total: Update on the card (it shows when there's no key, or after the expiry day), or API credits… in the gear menu or the right-click menu. The meter can't see them arrive. After the expiry day the card goes gray until you do. With more than one grant, type the soonest expiry, or update the balance after it.",
            ])
            Para("To add the key, open Terminal and run this, then paste the key when it asks (it never lands in your shell history):", secondary: true)
            Text("security add-generic-password -U -s \"\(ConsoleCredits.keychainService)\" -a console -w")
                .font(.system(size: 11, design: .monospaced))
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
            Para("The cost report needs a key that can read your organization's costs: an Admin API key (made by an admin in the Console's settings), or a personal key not tied to a workspace (Create key with Scope: Organization). Either works only once your Console account is set up as an organization (Console › Settings › Organization; free). An Admin key can also create keys and manage members, so keep it to this one keychain item. The key is read for each check and kept nowhere else. On the day you type a balance in, spend counts from that moment if a key is there; without one, from the next day (UTC, the world clock the Console uses).",
                 secondary: true)
        }
    }

    private var history: some View {
        HelpSection(symbol: Topic.history.symbol, title: Topic.history.title) {
            Para("Click History at the bottom of the meter or on the weekly card's \"Worth\" line, or right-click the menu bar and pick History…")
            Para("Each part has a title and, on the right, a one-line summary.")
            Bullets([
                "Value this week comes first (see the next section).",
                "5-hour windows: every window from the last 7 days, at its highest point (\"12 windows · none capped · busiest 58%\"). A solid bar was measured; a faded one is estimated from this Mac's records. A window that hit the limit stands past the cap line.",
                "This week: the week's climb (this Mac and cloud sessions) beside an even pace to the reset and where your average pace lands. The rest of the week is shaded. A young week says so (\"The week began 6 hours ago.\"); after an early reset the even pace counts from the reset.",
                "Plan fit: how the same use would have gone on Pro (1×), Max (5×, both limits) and Ultra (10× the week), as claude.com/pricing lists them. Each card says \"Fits\" or \"Doesn't fit\"; yours says \"your plan\" (pick it at the top; Value this week uses it too). \"–\" means not measured yet. Ultra's temporary 5-hour limit, before Anthropic verifies the account, is taken as the old Max 20×.",
                "At the bottom, four short notes: Estimates, Value, Plan fit, Models.",
            ])
            Para("With no 5-hour limit, the 5-hour windows and the rows about them are left out.", secondary: true)
        }
    }

    private var value: some View {
        HelpSection(symbol: Topic.value.symbol, title: Topic.value.title) {
            Para("The first thing in History: what your use since the weekly limit last reset would have cost at Anthropic's pay-as-you-go prices, instead of a plan.")
            Bullets([
                "The big number is the total. The one next to it is how many times your plan's weekly price that is: $20, $100 or $200 a month (Pro, Max, Ultra, from the plan picker in Plan fit), spread over 52 weeks.",
                "The bar splits it in three. This Mac (dark): Claude Code here, counted from its own records. Cloud sessions (mid gray): claude.ai/code sessions, project threads and each project's own chat, exact, from the list Anthropic keeps. Other (striped, because it's an estimate): claude.ai chat, the phone and other computers, worked out from your weekly %. The upright mark past the bar is your plan's week.",
                "The header says how long ago the week began (\"began 3d 12h ago\"), or \"reset early 2d ago\", and when it resets.",
                "A ~ before the total means it includes Other, so part of it is an estimate. With no Other, there's no ~.",
                "One column per day of the week, this Mac with the cloud stacked on top (Other can't be split by day). Days still to come are empty. A reset in the afternoon makes the first and last days partial, so the reset's weekday shows twice, each with its date (\"Mon 14\", \"Mon 21\"). Today's label is bold.",
                "Underneath, the same dollars by model, this Mac and the cloud together (this Mac alone with Cloud sessions off), and Anthropic's split of the week by app.",
                "Remote Control sessions run on this Mac aren't counted twice: their records here already are.",
            ])
        }
    }

    private var notifications: some View {
        HelpSection(symbol: Topic.notifications.symbol, title: Topic.notifications.title) {
            Bullets([
                "At 80% and 95% of the 5-hour, weekly and Fable limits, once each. The Fable ones come from a real reading of that limit, never an estimate. The per-model weekly rows don't send any.",
                "When a 5-hour window that went past 80% resets, so you know you're clear.",
                "When your pace is 30 minutes from hitting the 5-hour limit. With no 5-hour limit, the same warning for the weekly limit, once a week.",
                "When a session runs away (see Burning now).",
                "When exact readings stop: an hour of using Claude Code without one, so everything shown is an estimate. Usually a Claude Code update; try Sync. If the meter knows what went wrong, the alert says it in plain words, as the footer does. (A sign-out has its own notice instead.)",
                "For Claude Code's sign-in: three days before the first day it can end, on that day, and once when it has ended. Click one to open the meter at Sign in again.",
            ])
            Para("\"Send test notification\" checks they get through. If macOS is blocking them, it opens the settings to fix it.",
                 secondary: true)
        }
    }

    private var controls: some View {
        HelpSection(symbol: Topic.controls.symbol, title: Topic.controls.title) {
            Sample { Chip(text: "Sync", symbol: "arrow.clockwise") } says: {
                Para("Gets an exact reading right now. It never starts a new 5-hour window: if none is open, it tells you instead. With no 5-hour limit there is no window to start, so it always takes a reading.")
            }
            Sample { KeyCaps(keys: ["⌃", "⌥", "⌘", "U"]) } says: {
                Para("Control-Option-Command-U opens the meter from anywhere.")
            }
            Sample { KeyCaps(keys: ["⌘", "W"]) } says: {
                Para("Closes History or Help when it's in front, else the meter.")
            }
            Para("The gear button and a right-click on the menu bar have the same settings, in this order, then Help… and the version. The right-click menu adds Sync now and History… at the top and Quit at the bottom.")
            VStack(alignment: .leading, spacing: 3) {
                SettingRow(symbol: "arrow.up.forward.app", name: "Open at login", text: "starts the meter when you log in.")
                SettingRow(symbol: "calendar", name: "Weekly % in menu bar", text: "adds the weekly % to the title; the ring then shows the 5-hour %. Not there with no 5-hour limit.")
                SettingRow(symbol: "cloud", name: "Cloud sessions", text: "reads Anthropic's list of your cloud sessions and what each cost (on unless you turn it off).")
                SettingRow(symbol: "bell", name: "Notifications", text: "turns all alerts on or off.")
                SettingRow(symbol: "command", name: "Shortcut ⌃⌥⌘U", text: "turns the shortcut on or off.")
                SettingRow(symbol: "bell.badge", name: "Send test notification", text: "sends one now.")
                SettingRow(symbol: "creditcard", name: "API credits…", text: "types in your Console credit balance (see API credits).")
                SettingRow(symbol: "key", name: "Sign in again…", text: "runs Claude Code's sign-in in your browser (see Claude Code's sign-in). From the gear, the meter switches to the Usage tab first.")
            }
        }
    }

    /// Claude Code's sign-in (1.4): that it ends, how the meter says so, and the button.
    private var signInSection: some View {
        HelpSection(symbol: Topic.signIn.symbol, title: Topic.signIn.title) {
            Para("Everything exact in the meter is read with Claude Code's sign-in on this Mac: the 5-hour and weekly %, the Fable limit, your cloud sessions and usage credits. Anthropic ends each sign-in about a month after it is made, however much you use it. That is Anthropic's rule, and the meter doesn't get around it. It never shows, saves or renews your sign-in: it reads the date it ends, and holds the sign-in in memory only to ask Anthropic for your cloud sessions and usage credits.")
            Bullets([
                "Three days before the first day it can end, a note appears at the top of the meter (\"Sign-in ends between Sun, Jan 3 and Wed, Jan 6\") with a Sign in again button, and you get one notification. On that first day you get one more, and the note reads \"Sign-in can end any day now\".",
                "Once it has ended the note is red: \"Claude Code is signed out\", since when, and what isn't being read (the weekly %, the Fable limit, cloud sessions). You get one notification. Cards with no recent reading show — and \"Signed out, so no reading\" rather than a guess (the weekly and Fable cards once their reading is a day old), and the menu bar's number gets a ~ because it's no longer current. Until you sign in, the dollars shown are this Mac's only.",
                "Sign in again runs Claude Code's own sign-in for you: its page opens in your browser, you approve it there, and the meter reads everything again at once. Meanwhile the note says \"Waiting for you to finish in the browser…\" with a Cancel button, then \"Signed in, ends Jan 6\". It gives up after 5 minutes. If it doesn't finish, Open Terminal runs the same command in Terminal.",
                "Sign in again… is also in the gear menu and the right-click menu at any time, and at the top of History while the note is up.",
            ])
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Button("Sign in again") { signIn?() }
                    .controlSize(.small)
                Text("or in Terminal:").font(.system(size: 11.5)).foregroundStyle(.secondary)
                Text(SignInView.command)
                    .font(.system(size: 11, design: .monospaced))
                    .textSelection(.enabled)
            }
            Para("After you press it, open the meter to see how the sign-in is going.", secondary: true)
        }
    }

    private var sources: some View {
        HelpSection(symbol: Topic.sources.symbol, title: Topic.sources.title) {
            Bullets([
                "Exact readings come from Anthropic through a probe, a tiny request that costs a sliver of your limit: about once a minute while a 5-hour window is open (none while no window is open, since asking would start one; one opened on another device is noticed within about 5 minutes). With no 5-hour limit, while you're using Claude here or in the cloud. After a failure it waits longer.",
                "In between, the meter estimates from Claude Code's own records on this Mac, and from what your cloud sessions cost (Anthropic's list of them, read every 5 minutes).",
                "This Mac's records include advisor calls: a second model (Opus, say) that a session asks for advice in the middle of a turn. Each is priced at that model's own rates and counted with the session that made it.",
                "The Fable limit comes from Claude Code's usage report, which costs nothing to read.",
                "It can't see claude.ai chat, the phone app or your other computers. The next exact reading catches up, and until then the meter leans toward showing a bit too much rather than too little.",
                "Cloud sessions are counted from what each one cost. A session already running when the meter first saw it is spread evenly over its life, so only its share since the week began counts toward this week. One the meter lost sight of for a while has what it added since spread evenly over that gap.",
                "The first time it reads your cloud sessions, macOS may ask once to let it read Claude Code's sign-in from the keychain.",
            ])
        }
    }
}

// MARK: Topics

/// The sections the contents row can jump to, in the order they appear.
private enum Topic: CaseIterable, Hashable {
    case menuBar, top, fiveHour, weekly, fable, accuracy, burning, cold, usage, footer
    case usageCredits, credits, history, value, notifications, controls, signIn, sources

    var title: String {
        switch self {
        case .menuBar: "The menu bar"
        case .top: "Top of the meter"
        case .fiveHour: "5-hour window"
        case .weekly: "Weekly"
        case .fable: "Fable"
        case .accuracy: "Exact or estimate"
        case .burning: "Burning now"
        case .cold: "Going cold"
        case .usage: "Today / This week"
        case .footer: "Bottom of the meter"
        case .usageCredits: "Usage credits"
        case .credits: "API credits"
        case .history: "History"
        case .value: "Value this week"
        case .notifications: "Notifications"
        case .controls: "Sync, shortcut, settings"
        case .signIn: "Claude Code's sign-in"
        case .sources: "How it reads usage"
        }
    }

    var symbol: String {
        switch self {
        case .menuBar: "menubar.rectangle"
        case .top: "rectangle.topthird.inset.filled"
        case .fiveHour: "clock"
        case .weekly: "calendar"
        case .fable: FableCard.symbol
        case .accuracy: "scope"
        case .burning: "flame.fill"
        case .cold: "snowflake"
        case .usage: "sun.max"
        case .footer: "rectangle.bottomthird.inset.filled"
        case .usageCredits: "dollarsign.circle"
        case .credits: "creditcard"
        case .history: "chart.xyaxis.line"
        case .value: WeekValueSection.symbol
        case .notifications: "bell"
        case .controls: "gearshape"
        case .signIn: "key"
        case .sources: "dot.radiowaves.left.and.right"
        }
    }
}

/// Every section by name, three to a row; a click scrolls to it (a render draws the row without jumping).
private struct Contents: View {
    let jump: ((Topic) -> Void)?
    private static let perRow = 3

    var body: some View {
        let topics = Topic.allCases
        let rows = stride(from: 0, to: topics.count, by: Self.perRow).map { Array(topics[$0..<min($0 + Self.perRow, topics.count)]) }
        Module {
            ModuleTitle(symbol: "list.bullet", title: "On this page")
                .padding(.bottom, 2)
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 4) {
                ForEach(rows.indices, id: \.self) { i in
                    GridRow {
                        ForEach(rows[i], id: \.self) { topic in
                            Button { jump?(topic) } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: topic.symbol)
                                        .font(.system(size: 9.5))
                                        .foregroundStyle(.secondary)
                                        .frame(width: 13)
                                        .accessibilityHidden(true)
                                    Text(topic.title)
                                        .font(.system(size: 11.5))
                                        .lineLimit(1)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint("Scrolls to this section")
                        }
                    }
                }
            }
        }
    }
}

// MARK: Building blocks

/// The window's opening: the meter's ring as an icon, and what the app is for.
private struct HelpHeader: View {
    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Theme.track)
                Ring(fill: 0.62, tint: .primary, line: 4)
                    .frame(width: 24, height: 24)
            }
            .frame(width: 44, height: 44)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("How Claude Meter works")
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                Text("It shows how much of your Claude plan you've used, so a limit never takes you by surprise.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 2)
        .padding(.bottom, 2)
    }
}

/// A module with the section's symbol in its title.
private struct HelpSection<Content: View>: View {
    let symbol: String
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        Module {
            ModuleTitle(symbol: symbol, title: title)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, 2)
            VStack(alignment: .leading, spacing: 7) { content }
        }
    }
}

/// A paragraph that wraps rather than truncates.
private struct Para: View {
    let text: String
    var secondary = false

    init(_ text: String, secondary: Bool = false) {
        self.text = text
        self.secondary = secondary
    }

    var body: some View {
        Text(text)
            .font(.system(size: 11.5))
            .lineSpacing(2)
            .foregroundStyle(secondary ? Color.secondary : Color.primary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Short points with a quiet dot ahead of each.
private struct Bullets: View {
    let items: [String]

    init(_ items: [String]) { self.items = items }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(items, id: \.self) { item in
                HStack(alignment: .firstTextBaseline, spacing: 7) {
                    Circle().fill(Theme.quiet).frame(width: 4, height: 4)
                        .alignmentGuide(.firstTextBaseline) { $0[.bottom] + 1 }
                        .frame(width: 8)
                        .accessibilityHidden(true)
                    Para(item)
                }
            }
        }
    }
}

/// What the reader will see on the left, what it means on the right.
private struct Sample<Shown: View, Meaning: View>: View {
    @ViewBuilder var shown: Shown
    @ViewBuilder var says: Meaning

    static var column: CGFloat { 150 }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            shown
                .frame(width: Self.column, alignment: .leading)
                .padding(.top, 1)
            says
        }
    }
}

/// A word as the meter writes it, for Quick answers.
private struct Term: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.system(size: 11.5, weight: .medium))
            .monospacedDigit()
            .fixedSize()
    }
}

/// The ⚠ as rows and the footer draw it.
private struct WarnMark: View {
    var body: some View {
        Image(systemName: "exclamationmark.triangle.fill")
            .font(.system(size: 11))
            .foregroundStyle(Color.primary)
            .accessibilityLabel("Warning triangle")
    }
}

/// A Burning now row as the dropdown draws it: mascot, name, "$4.12/hr", "+2.5%/hr", its share bar under the words.
private struct BurnSample: View {
    var body: some View {
        HStack(alignment: .center, spacing: 6) {
            Mascot(pose: .run, color: ModelFamily.opus.full)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text("Fix login bug").lineLimit(1)
                    Spacer(minLength: 4)
                    HStack(alignment: .firstTextBaseline, spacing: 0) {
                        Text("$4.12").monospacedDigit()
                        Text("/hr").font(Theme.meta).foregroundStyle(.secondary)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 0) {
                        Text("+2.5%").monospacedDigit()
                        Text("/hr").font(Theme.meta)
                    }
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 54, alignment: .trailing)
                }
                ShareBar(fraction: 0.55)
            }
        }
        .font(Theme.row)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Fix login bug, 4 dollars 12 an hour, plus 2.5 percent an hour")
    }
}

/// A note set apart on a gray ground: a tip or a warning, told apart by its symbol.
private struct Callout<Content: View>: View {
    let symbol: String
    @ViewBuilder var content: Content

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Image(systemName: symbol)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(.primary)
                .frame(width: 14)
                .accessibilityHidden(true)
            content
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Theme.track))
    }
}

/// The menu bar title as it appears there: the ring, then the text.
private struct MenuTitleSample: View {
    let text: String
    let fill: Double
    var tint: Color = .primary

    var body: some View {
        HStack(spacing: 4) {
            Ring(fill: fill, tint: tint, line: 2)
                .frame(width: 11, height: 11)
            Text(text)
                .font(.system(size: 11.5, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(tint)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2.5)
        .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Theme.track))
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }
}

/// A ring filled clockwise from the top, like the menu bar's.
private struct Ring: View {
    let fill: Double
    let tint: Color
    let line: CGFloat

    var body: some View {
        ZStack {
            Circle().stroke(tint.opacity(0.25), lineWidth: line)
            Circle().trim(from: 0, to: fill)
                .stroke(tint, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .padding(line / 2)
    }
}

/// Keyboard keys, each in its own cap.
private struct KeyCaps: View {
    let keys: [String]

    var body: some View {
        HStack(spacing: 3) {
            ForEach(keys, id: \.self) { key in
                Text(key)
                    .font(.system(size: 11, weight: .medium))
                    .frame(minWidth: 20, minHeight: 19)
                    .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(Theme.track))
                    .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .strokeBorder(Theme.hairline, lineWidth: 0.5))
            }
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Control Option Command U")
    }
}

/// A setting from the menu: its symbol (as the right-click menu shows it), its name, and what it does.
private struct SettingRow: View {
    let symbol: String
    let name: String
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Image(systemName: symbol)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .frame(width: 14)
                .accessibilityHidden(true)
            (Text(name).fontWeight(.medium) + Text("  ") + Text(text).foregroundStyle(.secondary))
                .font(.system(size: 11.5))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
