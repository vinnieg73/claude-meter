# Claude Meter

Menu bar meter for Claude plan limits: the 5-hour window and the weekly cap, with the time
to reset, a pace projection, and where today's usage went by project.

```
◔ 23% · 18m          ← 5-hour window used · time to reset. ~ means estimated.
◔ 18m wk 41%         ← with weekly % in the title: the ring is the 5-hour %, then time to reset, weekly %.
◔ 41% · 3d4h         ← no 5-hour limit (verified Ultra): the ring and the number are the week's.
```

The ring fills to the exact 5-hour %. With the week in the title the 5-hour % is left to the ring, so the
item fits beside the notch (at most `10:49 AM wk ~100%`).

## What the dropdown shows

Two tabs under the header (v0.9.32): **Usage** has everything below except the two credit cards, which are on
**Credits** (with a Set up note until a Console balance is typed in). The tab you leave it on is kept
(`dropdownTab`). Each tab says its headline (v0.9.33): "Usage · 62%" (the 5-hour %, "~" when estimated) and
"Credits · $107 left", or in red, whichever tab is open, "Credits · out Nov 11" / "used up" when the API credits run
out before they expire. v0.9.32 had a red dot instead, which read like a notification that looking cleared. While
claude.ai extra usage is off, the 5-hour and weekly cards add "Extra usage is off, so you'll stop at this limit" (or
"Extra usage hit its monthly limit, …" when that's why) from 70%, in gray (red from 90%).

- **Claude Code's sign-in** (1.4): everything exact the meter shows is read with Claude Code's sign-in, and Anthropic
  ends each sign-in about a month after it was made (Nov 24, 2026: it ended, nothing said so, and for 16 days the
  dropdown showed this Mac's few dollars as if they were everything). The meter now reads when the sign-in ends
  (two dates in Claude Code's keychain record, nothing else from it) and says so on top of the Usage tab, in words:
  gray "Sign-in ends between Sun, Jan 3 and Wed, Jan 6" from 3 days before the first day it can end, gray "Sign-in
  can end any day now" from that day, and the one red state, "Claude Code is signed out", with since when and what
  isn't being read. Each has a **Sign in again** button, also in the gear and right-click menus ("Sign in again…"), in
  Help and on top of History. It runs Claude Code's own `claude auth login`, which opens the sign-in page in your
  browser; the notice says "Waiting for you to finish in the browser…" (Cancel; it gives up after 5 minutes), then
  "Signed in, ends Jan 6" or "Sign-in didn't finish: try again" (with **Open Terminal**, which runs the same command
  in a Terminal window). After a sign-in the meter reads everything again at once. It never reads, keeps or
  refreshes the sign-in itself, and can't make one last longer: the month is Anthropic's rule. While signed out the
  footer's "Probe failed" line doesn't repeat it.
- **Cloud sessions not read** (1.4): with Cloud sessions on and the list unanswered for 30 minutes, a gray line says
  "Cloud sessions not read since 6:41 PM: dollars since then are this Mac's only.", Today's total says "$3.10 this
  Mac · cloud not read", and the Fable line says "This Mac" unless cloud dollars are in its number.
- **5-hour window**: %, reset time, a chart of the window so far with a dashed pace line to
  the reset, and where that pace lands (or when it hits the cap).
- **No 5-hour limit** (Ultra, from 2026-10-30): Max 20x became Ultra ($200, listed as 10x Pro every week), and a
  verified Ultra account has no 5-hour limit (Anthropic verifies it by itself; until then it has a temporary one).
  The meter switches once two usage reports in a row (`/api/oauth/usage`, every 15 minutes) list the week but no
  `session` limit, and back at the first that lists one (`--status` says which: "5-hour limit: …"). Then the
  5-hour card, its alerts and History windows go, the menu bar is the week (`41% · 3d4h`, `~71% · Sun 9:40 AM`),
  Burning now's %/hr is of the week, the Weekly % in menu bar toggle is hidden, and probes run only within 10
  minutes of use here or in the cloud, or when the usage report's week is above the last reading (no window to
  open). Fixture `ultra`. Weekly runaways and "Going cold" prices use the weekly cap there (5% of the week in 30
  minutes flags a runaway; a cold row says "+0.6% of week"), and the usage report (`claude -p /usage`) runs every 30
  minutes: the 15-minute usage read already notices the week climbing.
- **Grayscale first** (1.0, finished in 1.1): bars, charts, numbers, chips (the "cold in 6m" one too), links ("History ›",
  "Update ›": primary text with their chevron) and Plan fit are gray; red from 90%, and orange only for a real
  alert (the pace will cap the limit before the reset: the title's "cap" time, the menu bar ring). The footer says a
  problem in words: red only for one that needs you (Open at login refused), primary for one that can wait (a failed
  probe with its ⚠, notifications blocked, the shortcut taken), gray with an ⓘ for what is only information (still
  reading the logs, no window to sync in). Help is gray too, apart from samples of a real state. The mascots keep their
  colours (an approved exception).
- **A fresh week** holds back today's pace (no cap time, no "cap" title, no History projection from one sitting) until
  it is a day old; the 7-day average speaks alone before that.
- **Weekly · Fable**: Max and Ultra have a separate weekly limit for Fable (up to half the week). Its card (gray like the others) shows that
  limit as Claude Code's own usage report last gave it, exact as of then, and under it your
  Fable use as points of the overall windows: this Mac's turns and (1.3) what cloud sessions on Fable
  cost, from the sessions list ("This Mac + cloud: ~3% of the week ($39.40)"; "Mac + cloud: …" beside a
  5-hour part; "This Mac: …" with Cloud sessions off or the list not read yet). Each part of a cloud
  session's spend counts under the model the session was on when the meter read it. A plan without the limit gets "No separate Fable limit on your plan"
  instead. The card appears when a limit is known or Fable was used this week, here or in a cloud session. In Burning now a Fable session wears
  the pink Fable mascot. The Fable limit alerts at 80% and 95%, like the other two (see [Notifications](#notifications)).
- **Usage credits** (v0.9.30, Credits tab): extra usage on the Claude plan (claude.ai › Settings › Usage), read with the
  Claude Code sign-in like `/usage` does: this month's extra-usage spend against its monthly limit (a bar, red when
  the limit is reached and extra usage is off) and the prepaid balance. Shown once extra usage was ever on.
- **API credits** (v0.9.30, Credits tab): the prepaid Console credit balance (platform.claude.com) that pays for API-key
  calls, separate from the plan's limits. Shown only once you type a balance in (gear menu or right-click →
  **API credits…**: what's left, optionally the grant and its expiry day). No API returns the balance, so the
  typed number is the anchor. With a Console key in the keychain, the Admin API's cost report is taken off it
  and the card says "Console", with spend since and the $/day pace over the last 7 days; red only when that pace runs it out
  before the expiry day, or it's used up. Gray after the expiry day until you type the new balance. See
  [API credits](#api-credits).
- **Weekly**: the same without the chart, plus per-model weekly buckets when a reading has them, and (v0.9.34)
  "Share by app: Code 86% · Chat 8% · Cowork 4% · Duet 2%": Anthropic's split of the week by app, `seven_day_breakdown` in
  the same `/api/oauth/usage` read as Usage credits (every 15 minutes). The named apps show even at 0% (so a 0% says
  it's counted); Other only from 1%. Hidden once that week is over. History repeats it under Value this week.
  The forecast leads with your average pace (from exact readings only: this week's average
  until the history log covers 3+ days, then a 7-day average) and gives today's pace second,
  plus a **budget**: what's left per day to last to the reset, against what you average.
  A log-based average isn't used because the logs price each model differently, and a model
  change inside the span (Opus 5 to 5.5, Sep 22) skews it.
- **Accuracy**: an exact reading is compared with what the meter would have shown for that
  moment knowing only a reading 15 to 60 minutes older (the estimate you'd see if readings
  stalled), at most one check per window per 15 minutes (`checks` in `state.json`); the dropdown
  shows the typical error. Readings come about once a minute while you work, so comparing with the
  previous one would measure almost nothing. Whole percents make ±0.5 the floor.
- **Burning now**: each session that spent in the last 15 minutes, by title, with $/hr and
  points of the 5-hour window per hour. Titles come from the desktop app's session records
  (`~/Library/Application Support/Claude/claude-code-sessions`, read once a minute), else the
  transcripts' `custom-title` / `agent-name` lines, else the project. A Remote Control session the
  app never titled ("Remote Control session (from a project)"; its thread's title is only on
  Claude's servers) goes by the app's one-line summary of its last turn (`postTurnSummary`), else
  the project. When two rows in Burning now
  and Going cold share a name (two threads in one folder), each says when it started ("Started 1:05 PM"
  under a burning name, "· started 12:21 PM" after a cold one), so you can tell they're different sessions.
  The start never changes, so a session keeps its tag as it moves from Burning now to Going cold. One whose
  start is too old for the logs (or that started the same minute as its twin) says when it last ran instead.
  Hover a row for its whole name and, in Burning now, its model. Since 1.4 a cloud session whose cost rose in the
  last 15 minutes is a row too, with "Cloud session" under its title: $/hr from what the sessions list added in
  those 15 minutes (the list is read every 5 minutes, so a cloud row can lag that long), the model the session was
  last on, never in Going cold or the runaway warning (the list carries no token counts to judge those by).
- **Going cold**: sessions idle 15+ minutes whose 1-hour prompt cache expires soon, and what
  their next message would cost on top of a warm one once it has (the whole context is
  re-written at 2x input instead of read at the cache price). Priced and timed by the session's own last turn
  (its context, its model), not a subagent's that answered after it.
- **Mascots**: the Claude Code mascot (the worker band's pixels, drawn in `Mascot.swift`) in each
  session's model colour: purple Opus, orange Sonnet, teal Haiku, pink Fable, yellow for anything
  else. The colour (and the model in the row's tooltip) is the session's own: its newest main-loop turn, not a
  subagent's (`isSidechain`, or a transcript under `subagents/`), whose spend still counts in the row; only a session
  with no turn of its own in the logs goes by its helper's. A running crew in the header ("3 working", one per Burning now row, five at most), a bobbing
  mascot on each Burning now row, a small eyes-shut one in a dimmed colour on each Going cold row,
  and still ones labelling the limit cards. Going cold rows take two lines (the name, then when it
  goes cold and the extra cost), and a Burning now row's last-ran tag sits under its name, so names
  read whole. They move only while the
  dropdown is open, never under Reduce Motion. The menu bar keeps its ring.
- **Today / This week**: spend today by project and (1.3) by cloud session ("Cloud: …", a gray bar,
  by title, from the sessions list), or each one's share of the weekly limit, plus
  "Other", what neither accounts for (chat, the phone, other computers). Today's total is this Mac
  plus cloud ("$55.94 · $3.10 this Mac · $52.84 cloud"; beside the picker, where that won't fit,
  "$78.97 · $13 Mac + $66 cloud", or at the least "$6.1k · this Mac + cloud"; the tooltip has each part
  and this Mac's tokens and cache). With no
  cloud spend today it is this Mac's alone, as before ("$3.10 · 3.4M tok · cache 94%"). The models line
  and the 7 day bars count both too; each part of a cloud session's spend counts under the model
  the session was on when the meter read it.

**Runaway alert.** A single session that uses 20%+ of the 5-hour window within 30 minutes
gets a ⚠ in Burning now and one notification per window, to catch loops and large workflows
while you're away. It keeps its ⚠ row, at the top, for those 30 minutes even once it has gone quiet.

**Cap warning.** When the 5-hour pace hits the cap at least 10 minutes before the reset, the
menu bar switches to `31% · cap 10:49 AM` in orange (the time says AM or PM; the word "cap" goes when the title would not fit beside the notch), and one notification fires when the cap
is 30 minutes out. It clears once the pace lands under 95% at the reset. With no 5-hour limit the week gets the
same title and the same notification, once a week, when the last day's pace puts the weekly cap 30 minutes out
(never in a week's first day, when that pace is held back).

**History** (button, or right-click → History…): Value this week (the week so far at
pay-as-you-go prices, as a multiple of what the plan picked in Plan fit costs for a week, by day and
by model; the weekly card carries it as one line, "Worth $540 so far · 11.7× your plan"), every 5-hour window of the last 7 days at its
peak, this week's climb against an even pace, and plan fit: how the same usage would have
gone on Pro, Max and Ultra (Max 5× Pro on both limits; Ultra 10× the week, no 5-hour limit, its temporary
one taken as the old 20×). Exact readings are logged to `history.jsonl` from 0.6 on;
windows before that are estimated from the logs.

**Value this week** is three parts, three grays on one bar: **this Mac** (Claude Code turns from
the transcripts, priced by `Pricing.swift`), **cloud sessions** (claude.ai/code sessions and project
threads, exact: the `cost_usd` Anthropic's sessions list reports for each, see [Cloud
sessions](#cloud-sessions)), and **Other** (claude.ai chat, the phone, other computers: the weekly
points neither of the first two accounts for, in dollars at the weekly cap, so an estimate). Total =
this Mac + cloud + Other. A "~" before the total means Other is in it; with the cloud accounting for
everything beyond this Mac there is no "~". The day columns stack the cloud on this Mac (Other can't
be split by day). Under the legend, Anthropic's split of the week by app (Claude Code, Chats, Cowork, Claude Duet)
says what Other is made of in percent; Anthropic gives no dollars for it. Before v0.9.26 the cloud part hid in "Elsewhere", which usually read about $0
because the weekly cap was calibrated from readings that included it; the total was then a floor.

**Help** (gear menu, or right-click → Help…): a window that explains everything above in plain
words, section by section.

**Shortcut** ⌃⌥⌘U opens the dropdown from anywhere (Carbon hot key, no accessibility
permission needed). Right-click the menu bar item for Sync, History, Help and settings: open at
login, weekly % in the title, cloud sessions, notifications, the shortcut.

## Where the numbers come from

Anthropic's limits are exact only on Anthropic's side. The meter takes an **exact reading**
once a minute while a 5-hour window is open and fills the time between from the **local logs**:

| Source | What | When |
|---|---|---|
| `~/.claude/projects/**/*.jsonl` | every Claude Code turn on this Mac: model, tokens, project | continuously (tailed every 10s); `CLAUDE_CONFIG_DIR` is honoured, read from your login shell since apps don't inherit it, and symlinked project folders are followed |
| advisor calls (1.4) | a turn that asked a second model for advice carries that call inside its `usage.iterations` (`type: "advisor_message"`, its own `model`), outside the turn's totals. Each is counted as a turn of its own at the advisor model's price, as a helper's (it doesn't set a row's model). Before 1.4 they weren't counted: 473 calls, $537 from Oct 7 to Dec 8, 2026 | with the transcripts |
| probe | Claude Code's `rate_limit_event` (exact) | once a minute while a window is already open, whether or not anything was logged here (use this Mac can't see, like cloud sessions or claude.ai, moves it too); with no window open, only once one opens, from a message here or a window Claude Code's usage report lists (checked every 5 minutes, for use elsewhere), since a probe would open one; **Sync** on demand |
| usage report | `claude -p /usage`: the weekly Fable limit (exact); the probe's `rate_limit_event` doesn't carry it (it did Sep 25–30, 2026, as `seven_day_fable`) | a local command, so nothing spent and no window opened, and not behind the probe's window gate: every 5 minutes while Fable is in use here or, with a 5-hour limit, no window is known to be open (how a window opened elsewhere is found), every 30 otherwise, when the held reading's week ends, and on **Sync** |
| statusline tap | Claude Code's own `rate_limits` (exact) | whenever a **terminal** `claude` session redraws its statusline; the desktop app never runs it (Claude Code 2.1.302 still sends `rate_limits` in the statusline input, checked Nov 4), so weeks of silence are normal when you work in the desktop app, and the footer only shows the line while a reading is under 6 hours old (`--status` says when it last spoke) |
| `tap.json` drop-in | any exact reading, from anywhere (Claude Dashboard writes one as `source: "dashboard"`); counted like the statusline tap (it can raise a window or start a later one, never lower one), since a drop-in is dated when written and can carry an older number | when written |
| usage credits | `GET https://api.anthropic.com/api/oauth/usage` (`extra_usage`: `used_credits`, `monthly_limit` in minor units, `spend_limit_reached`, `is_enabled`) and `GET /api/oauth/organizations/<org>/prepaid/credits` (`amount` in cents), with the Claude Code sign-in (held in memory) | ~25 s after launch, then every 15 minutes |
| cost report | `GET https://api.anthropic.com/v1/organizations/cost_report` (`bucket_width=1d`, `limit=31`, every page): real billed spend for the **API credits** card, with the key in the keychain item `Claude Meter Console key` (read per check, held in memory) | ~15 s after launch or a new balance, then every 15 minutes while a balance is set and a key is there |
| sessions list | `GET https://api.anthropic.com/v1/sessions` (default, `tags=hearth-thread`, `tags=hearth-overview`, `tags=rc-child`; `limit=100`, every page): each cloud session's title, model and exact `cost_usd`, with the Claude Code sign-in on this Mac (read only, held in memory); the same feed Swarm Watch and Claude Dashboard read | ~20 s after launch, then every 5 minutes (15 after a 429) while **Cloud sessions** is on |

A turn is logged once per content block, and the first copy can be written mid-stream with a
partial output count; the meter keeps the largest copy of each. Each turn is weighted by API
list price (`Pricing.swift`); a model the table doesn't know is priced as the newest of its
family (a vendor's prefix, as in Bedrock's `us.anthropic.claude-…`, is ignored). An exact reading fixes the
$-equivalent that equals 100% of each window (the *cap*); between readings the % moves by
logged spend ÷ cap. Checked 2026-09-24: estimate 22% vs exact 23% after 12 heavy minutes.
A reading teaches a cap from 10% used (5-hour) or 5% (weekly), where whole-percent rounding stops
dominating it. The *first* weekly cap (none learned yet, as on a fresh install) waits for 10% too:
each later reading only nudges a held cap, so one taken at 5% lingers (v0.9.27; from a blank state on
Oct 23 a 5% reading gave $142 against a real ~$209, and "This week" stood above the weekly card for
an hour). The weekly cap is the larger of the week's average (spend since the week began ÷ its %) and the last
day's climb (spend since this week's reading of a day ago ÷ the points gained, from 10 points): from Oct 28–30
each point took more spend as the week went on, the average lagged at $2.2–2.7k against ~$3k, and the estimate
ran 14% ahead of the readings (v0.9.35).

What the estimate cannot see: claude.ai chat, the phone, other machines. Those are corrected
at the next exact reading, and they push the cap estimate low, so the meter errs high. Cloud
sessions it can see (since v0.9.26): their spend from the sessions list counts with this Mac's turns
when a reading teaches the cap, in the estimate between readings and in the pace, so cloud use no
longer shrinks the cap.

**Early resets.** Anthropic sometimes resets a window's usage before its reset time (Oct 7: the
weekly went from 87% to 0 mid-week, same Wednesday reset; the 5-hour window moved to a new one
that began before the old one was due). A probe reporting a drop of 3+ points for the same window,
or a 5-hour window that began before the held one was due, is taken as that: the window counts
from the last time the old one was measured (`restartedAt`), its 80%/95% alerts can go out again,
"This week" and the weekly pace count from there, and History's week drops to 0 and cuts the old
window short. It calibrates from there too, unless the reset was noticed more than 30 minutes
after the last measurement: it still counts from that measurement (the spend since is real, and at
worst a little of the old window's lands in the new one), but nothing says when in between it
happened, so it teaches no cap. A window that ran past 80% and is cut short gets the same "back to a
full window" alert as at a normal reset. A smaller drop from
a probe, and any lower or unchanged % from the statusline, is an old number re-sent; once a window
has been reset early the statusline is ignored for it, since it may redraw numbers from before.

**A window nothing measures.** If readings keep arriving but one window isn't in them for ten
minutes (a probe left the weekly out for an hour after the Oct 7 reset), its % is the last
measurement plus this Mac's spend since, which says nothing if Anthropic reset it in between: on
Oct 7 the card read 97% for a week at about 10%, and a false "weekly at 95%" went out. Such a window
is *stale*: the card still estimates, but no 80%/95%/cap alert is raised from it until it is measured
again, when it is raised as usual. So is a window that has lapsed since the last reading (the Mac slept
across the reset, say): until a reading measures the one open now, its % is this Mac's spend alone.
After an early reset the pace ("At this pace…") and the 5-hour chart count from the restart too.

## Build

```bash
./scripts/build.sh --install     # → ~/Applications/ClaudeMeter.app, launched
```

The log index is cached at `~/Library/Caches/ClaudeMeter/index.plist` (a warm launch reads
it in about a second instead of scanning every transcript; delete it to force a full scan).

`ClaudeMeter --render out.png [--dark] [--history | --help-page]` draws the popover (or History, or
Help, whole rather than scrolled) offscreen and
prints the menu bar title, for checking the UI without screen-recording access. `--fixture <name>`
draws a made-up state instead of the live one (`Fixtures.swift`), and `scripts/render-all.sh <dir>`
renders every state, light and dark, plus History, Help and the menu bar ring. A render that couldn't be
drawn or written exits 1, and a mistyped command exits 2.

`~/Applications/ClaudeMeter.app/Contents/MacOS/ClaudeMeter --status` prints how the app is
set up (open at login, notification permission, CLI found) and what it last knew (last exact
reading, when Claude Code's sign-in ends ("sign-in: ends between Sun, Jan 3 and Wed, Jan 6, checked 2m ago", 1.4),
the cap warning shared in `state.json`, the cloud sessions list's state and last read, the
week's and today's cloud spend, calibrated caps, accuracy). `ClaudeMeter --cloud-check` reads the sessions list once and prints the row count,
each listing's rows and pages, the week's cloud spend, what the read would book on top of `cloud.json` (new
entries, how much of it into this week and today) and the state, writing nothing (exit 0 when the list answered).
`--cloud-check --detail` (1.4) prints the list session by session beside what `cloud.json` holds for each, so a
session that is missing or booked low shows; `--query "tags=x"` reads one more listing of your own, and a
`session_…` id prints that row whole. GET only, nothing written.

`swift scripts/make-icon.swift [previewDir]` redraws `Resources/AppIcon.icns` (and, given a folder,
writes a 1024px PNG and a contact sheet of every size there).

## Replay test

```bash
./scripts/replay.sh
```

Builds the working tree and steps the real meter code through this Mac's history log and
transcripts with a moving clock, from a blank state (calibration learned along the way). Reads,
never writes (the store is read-only, so not even a harness can add to the history log), apart
from starting your login shell once to find `CLAUDE_CONFIG_DIR` when it isn't set; exits non-zero
on a failure. It checks:

1. **Window openings**: after each reset, the estimate of the next window's reset, made from what
   was known at the reset, matches the real one within a minute. A transcript line is written when
   the reply arrives, so a first message logged within a minute of a 10-minute mark may have opened
   the slot before; there either slot passes (the probe a minute later reads the real reset).
2. **Probe gate**: between a reset and the next message a probe would not run (it would open a
   window); right after that message it would. Also just after a reset whose next window was opened
   away from this Mac (cloud sessions, the phone) over a minute later.
3. **Alerts**: none goes out twice for the same window unless Anthropic reset it early in between,
   and every threshold, cap warning and runaway the dropdown called for was sent, and every
   threshold alert has a reading of that window behind it, one with no reading of its window at
   all included (alerts go to a recorder, not macOS).
4. **Accuracy**: estimates 15 to 60 minutes after a reading, typically within ±1.5 points
   (5-hour) and ±1.0 (weekly), and growing as much as the readings say (1.00 ± 0.12, which
   catches a wrong cap that the typical error is too coarse to see). It also fails when more than
   10% of estimates (and at least 3) drew the wrong window and so couldn't be scored. The logs' 8
   days are counted back from the newest reading, so the same history gives the same verdict
   whenever it's replayed.
5. **Consistency**: the early resets the meter recorded are the ones the readings show; the
   "This week" shares never add up to more than the weekly card for 5 minutes or more (a brief run, as when a cloud
   rise Anthropic's % never counted, is listed and allowed: a wrong cap would last); History's windows don't overlap,
   don't hold another window's readings, there is one window for each group of readings (an early
   reset's is its own, not stuck on the one it cut short), and an uncapped one doesn't peak above
   its readings.

6. **Synthetic cases**: made-up states the history log may never hold, run after the replay at a
   moment long before any real history: after an early 5-hour or weekly reset the pace and the 5-hour
   chart count only the spend since it; a window that lapsed since its last reading is stale and
   raises no 80%/95% alert; the probe gate keeps two minutes clear of a walked window's reset; a
   reading's open window is probed with nothing logged on this Mac; and the cloud sessions list is
   booked right (a first sighting whole, rises at their update, nothing twice across a relaunch, a
   fall re-based, Remote Control sessions on this Mac apart) and counted right (the week's cloud part
   and its days, the "Cloud: …" shares, Other as the remainder, the estimate between readings, the
   weekly cap). Since 1.3 (Nov 19): a made-up list of 250 threads is read to its end, the coordinators' listing with
   it; a thread past the first page known at an old cost is booked as its rise alone, spread over the gap; a later
   page that fails keeps the pages before it and books nothing for the rest; a sign-out or a 429 on any page stops
   the read with nothing; an endless list stops at the page ceiling and a cursor that doesn't move stops at once;
   and Today (total, "Cloud: …" rows, models), the 7 day bars and the Fable line count the cloud sessions, and
   with Cloud sessions off read as before. Since Nov 10: with no 5-hour limit the weekly cap warning goes out once when the cap is 20 minutes
   out, and not for a cap two hours out or a week nothing has measured lately; a Fable reading at 96% alerts 80 and
   95 once, and nothing after its week lapsed or on a plan with no Fable limit; a Fable session whose newest turn is
   a Haiku subagent's stays Fable in Burning now (its $/hr counting the subagent) and in Going cold; and the API
   credits pace divides by the days the report reaches back. Since 1.4 (Dec 9): a cloud session whose cost rose in
   the last 15 minutes is a Burning now row at the right $/hr and one that rose two hours ago isn't; History's By
   model counts cloud spend by model; a sessions list unread for three hours is said and one read ten minutes ago
   isn't; a cost that fell is noted and books nothing; a logged line with an advisor call gives two turns, the
   advisor's at its own model's price; and Claude Code's sign-in: its end read from a made-up keychain record, the
   notice and one alert each at 5 days, 2 days and past the end, cards blind once the record says signed out, and
   the Sign in again button with a stand-in for the command (one press starts it once, Cancel stops it, 5 minutes
   gives up, a late answer is ignored, a new sign-in clears the signed-out state). The replay's meter has no real
   command to run, and a check says so.

The cloud sessions' spend comes from `cloud.json`'s ledger as the running app left it (read only), fed in
as a feed running all along would have booked it: each entry whole once its time has passed, before that
the part of its span gone by. Without it (before v0.9.32) the replay learned the caps from this Mac's
spend alone, and with most use in cloud sessions since Oct 25 it failed the accuracy, growth and shares
checks on a meter that was fine. With no `cloud.json` (the setting always off) it replays without them.

It also fails when it ran too little to mean anything (fewer than 6 openings, 15 gate points or
30 accuracy checks, each scaled down when the readings span under 3 days, but never below one). The weekly floor is lower the less of the week the logs cover: they reach back
8 days, so just after a weekly reset there is little or nothing to check, and that isn't a failure.
Nor (1.4) are readings too far apart to check: a check needs a measured reading 15 to 60 minutes before it, so
after days signed out the floor is at most half of what could be checked (Dec 9, 2026: 3 checks from 5 readings
in 3 days failed a floor of 21 on 1.3 and 1.4 alike). And the growth figure (how much the estimates grew over what
the readings measured; a wrong cap shows there) sets aside a check that came up 2 points or more short with under a
third of the rise estimated: that is use neither this Mac's logs nor the sessions list can see (Cowork, chat, another
computer), which no cap could have estimated. The report says how many and when. If a third of the checks that moved
look that way it is the cap after all, and nothing is set aside. (Dec 14, 2026: the week rose 9 points between
8:20 and 9:11 PM beside spend worth about 3 of them, so about 6 came from use neither source shows; 2 checks,
7 points, were set aside, and without that rule 1.3 and 1.4 alike failed "grew 0.60×" on a cap that was right.)
It's the full 30 once the week's readings span half a week, scaled down below that, and with under
a day's worth it asks for none (and judges no fewer than 8 checks). The openings floor was 8 until
v0.9.27: with cloud and phone use, 7 of the 8 days' 16 windows on Oct 25 were opened away from this
Mac (which can't be checked), leaving 7. More openings skipped before calibration than checked still
fails.

Each reading is replayed with only the windows it measured: the history log also keeps windows
carried over from earlier readings (past the 5-hour cap the probe stopped reporting the weekly), and
those aren't new measurements. Checks 1 and 2 judge from the state at the reset, so readings the pre-0.8 probe took seconds
after a reset (which opened those windows itself) don't count against today's code. Openings that
an early reset moved, or that were opened away from this Mac, are skipped. Each check was
confirmed to fail when the fix it guards is removed.

What it doesn't cover: `sync()` (the once-a-minute cadence, the retry backoff, stamping at launch
and the rule that a rejected answer isn't asked for again while idle), the statusline tap, and
early resets beyond the ones in the data (it can only replay what the history log holds, and the
log keeps five weeks).

## Uninstall

```bash
./scripts/uninstall.sh
```

Quits the app, removes its login item, the app, its data and cache, its preferences, and the
statusline entry in `~/.claude/settings.json` (only if it is exactly the tap; a statusline that
runs something else too is left for you to edit).

## Probe

One headless Claude Code turn: `claude -p ok --model haiku`, a one-line system prompt, no
tools, no MCP servers, no saved session, none of your settings or hooks
(`--setting-sources ""`, `disableAllHooks`), run in an empty folder. Claude Code reports the plan
limits alongside the reply (`rate_limit_event` → `unifiedWindows`, utilization as a fraction).
About $0.001 of usage per run, so at most ~$0.06/hr while you work (about 0.03 points of the
5-hour window per hour) and nothing while idle.

- **It never opens a window.** A probe is a request, and a request opens a 5-hour window if
  none is open, which would move your reset. So it only runs while the last reading's window is
  still open, or once you've sent something since it reset; a forced Sync with no window open
  says so instead.
- It finds the native installer, Homebrew, npm (with node on its PATH), Volta, Bun and nvm.

- It strips `ANTHROPIC_BASE_URL`, `ANTHROPIC_API_KEY` and `ANTHROPIC_AUTH_TOKEN` first. The
  desktop app sets the first for everything it launches, and any of them would move the call
  off the subscription onto API billing.
- It needs the Claude Code CLI signed in to the subscription (`claude` → `/login` → Claude
  account). The probe never reads the token; Claude Code refreshes it itself (only the cloud
  sessions list reads it, see below). If the CLI is
  signed out (or missing), the footer says so and the probe retries every 5 minutes (it fails at
  once and spends nothing); any other failure (offline, a slow machine) retries after a minute,
  doubling up to 30 minutes.
- Not in the last two minutes before a window's reset, whether a reading or this Mac's own messages
  say when that is: a probe launched then could reach the API after it and open the next window.
- Each reading is stamped when its probe starts (when it answers, if it took over 90 seconds, say
  the Mac slept), and a probe is called for
  only by activity logged after the last one started, so a turn logged while it ran is not lost
  and an answer that was turned away is not asked for again while you're idle. A statusline reading
  taken in while a probe runs is newer than the probe's, but the probe's answer still goes through,
  window by window, so an early reset it measured is not lost.

### Usage report

The same launch with `-p /usage --output-format json` prints Claude Code's usage report as text
inside one JSON object: "Current session: 46% used…", "Current week (all models): 40% used…",
"Current week (Fable): 7% used · resets Oct 14 at 3pm (America/New_York)". It is a local command
(no model request, `total_cost_usd` 0), so it costs nothing and never opens a window. The meter
reads the Fable line's % and reset (the reset text is parsed; failing that, the weekly window's
reset is used, since the Fable week ends with it) into `fable` in `state.json`; `fableChecked` says
when the report was last read, and `fableNone` when it last listed limits but no Fable line in a report
that can't be one served from Claude Code's cache (which leaves the per-model limits out): one that
lists another model's limit, with no Fable limit ever read, or over a day after the last one's week
ended. Just after the week rolls
over, a report without the line leaves the card waiting for a reading instead of saying the plan has
no limit; a reading still in its week is kept either way. The "Current session" line's reset goes into
`sessionResets`: a window listed there that ends later than the last reading's counts as open for
the probe gate, which is how a window opened in a cloud session or on claude.ai gets probed. The
reset is read with or without a date ("Oct 14 at 3pm", "10:50pm" as the next time the clock reads
that, "tomorrow at 9am", "Wed at 3pm", "in 4 hr 45 min"); a 5-hour reset more than five hours out
is taken as a misreading and ignored. With no
window known to be open the report is read every 5 minutes for this. The 5-hour and weekly % in it
are not used as readings (the probe has them, with `unifiedWindows`' precision).

## Statusline tap

`claude-meter-tap` (inside the app bundle) is a Claude Code statusline command. It saves the
exact `rate_limits` block only when it is newer than the one saved: a window that climbed, or a
later window (with two sessions open, an idle one redraws the older numbers it last had). The statusline redraws without new API calls
and stamps the time it drew, so from it only a higher % than the meter already has counts as a
new reading, and a window it leaves out (it drops one the moment it resets) is kept as the reset
to walk on from. It prints `Opus 5.5 · 5h 23% · 7d 28% · ctx 21%`, each percentage (the limits
and the context) in yellow from 70% and red from 90% (of the whole percent shown), plain when `NO_COLOR` is set and not empty
(no-color.org). Registered in
`~/.claude/settings.json`:

```json
"statusLine": { "type": "command", "command": "~/Applications/ClaudeMeter.app/Contents/MacOS/claude-meter-tap" }
```

## Dropping in a reading

Write `~/Library/Application Support/ClaudeMeter/tap.json` (epoch seconds):

```json
{ "at": 1790289060, "source": "app",
  "rate_limits": { "five_hour": { "used_percentage": 23, "resets_at": 1790290200 },
                   "seven_day": { "used_percentage": 28, "resets_at": 1790794800 } } }
```

State (last exact reading, calibration, notifications sent) is in `state.json` next to it. A
state file this version can't read is kept as `state.unreadable-<time>.json`, never overwritten.
`history.jsonl` keeps five weeks, a line per reading (about one a minute while you work, a few MB
at the most). A reading dated in the future is ignored, and `at` may be in seconds or milliseconds.

## Reading the meter from another tool

`state.json` is the one file other tools read (the usage band above Claude Code's prompt does). It is
rewritten whole, atomically, with keys sorted and dates as ISO 8601 UTC to the millisecond
(`2026-11-11T19:47:08.767Z`). What a reader can rely on:

- `lastExact`: the newest exact reading. `at`, `source`, `weekly` and `fiveHour` (each `pct`, `resetsAt`,
  `at`, and `restartedAt` after an early reset), and `noFiveHourLimit: true` on a plan with no 5-hour
  limit (there is no `fiveHour` then).
- `fable`: the separate weekly Fable limit (`pct`, `resetsAt`, `at`), missing when none is known.
- `capWarning` (1.2 on): the cap warning exactly as the menu bar shows it, so a reader needn't work out
  its own from `lastExact` and disagree with the meter.

```json
"capWarning" : {
  "at" : "2026-11-11T19:47:08.767Z",
  "capAt" : "2026-11-12T07:49:00.000Z",
  "resetsAt" : "2026-11-18T19:00:00.000Z",
  "window" : "week"
}
```

- `window`: `"week"` or `"fiveHour"`, the window that leads the menu bar (the week on a plan with no
  5-hour limit, the 5-hour window otherwise).
- `capAt`: when the pace reaches the cap, the same time the orange title and ring use (the held warning,
  which stays on through a wobbling pace, not a card's raw "today's pace"). **Left out while the meter
  isn't warning**; read a `null` the same way.
- `resetsAt`: that window's reset. Left out when the meter has no such window to show.
- `at`: when the meter worked this out.
- No `capWarning` at all: the file was written by a meter older than 1.2 (or one that hasn't read its logs
  yet). Then, and only then, a reader is on its own.

The file is rewritten at every exact reading as before, and also when the warning turns on or off, moves
to another window or reset, or its cap time moves by 5 minutes; failing all that, every 10 minutes while
the app runs, so `at` stays fresh. Treat a `capWarning` whose `at` is more than 15 minutes old as stale
(the app has quit or the Mac slept), and one whose `resetsAt` has passed as belonging to a window that is
over. `--status` prints it ("shared cap warning: …"). Nothing in the meter reads it back.

## Cloud sessions

The cloud sessions list is the one Swarm Watch and Claude Dashboard read (Swarm Watch's
`Bridge.fetch` and `Credentials`, copied into `CloudFeed.swift`): GET only, on
`https://api.anthropic.com/v1/sessions` with `anthropic-version: 2023-06-01`, `anthropic-beta:
ccr-byoc-2025-07-29` and `x-organization-uuid` from `~/.claude.json` (`oauthAccount.organizationUuid`).
The token is Claude Code's own, read with `/usr/bin/security find-generic-password -s "Claude
Code-credentials" -w` off the main thread (the first time, macOS may ask to allow it), held in memory,
never written, logged or refreshed, and re-read once on a 401/403. Four listings: the
default one, `tags=hearth-thread` (project threads), `tags=hearth-overview` (project coordinators: the
session behind each project's own chat, titled `Project coordinator ("Utilities")`; it has a cost and is
in no other listing) and `tags=rc-child` (Remote Control children).

Each listing is read to its end (1.3): `limit=100` (the most the list allows), then `after_id=<last_id>`
while the answer says `has_more`, at most 30 pages (3,000 sessions) a listing. The list is ordered
newest-created first and before 1.3 only its first 50 rows were read, so a thread made more than 50
threads ago and still in use was never read again and its spend never booked; the coordinators were
never read at all. (Nov 19: 138 threads, 280 coordinators, 166 Remote Control rows; 8 GETs a read
where there were 3. It grows by a GET per 100 new sessions.) A sign-out or a 429 on any page stops the
read with nothing booked; any other failure ends that listing and keeps the pages already answered.
A session on a page that wasn't read books nothing, and the next read that lists it books its rise.

`~/Library/Application Support/ClaudeMeter/cloud.json` (0600) keeps each session as last read (id,
title, `cost_usd`, `created_at`, `updated_at`, model, folder; 60 days after it was last listed) and a
ledger of the spend each read saw (14 days):
- A session seen for the first time is booked whole, dated at its `updated_at` (not now) and spread
  over its life from `created_at`, so a launch mid-week doesn't pile old spend onto today, and a
  session already running before the week began counts only its share since.
- After that each rise is booked at the `updated_at` that carried it (or the read's time if that
  didn't move), spread from the read before. A cost that fell is the new base; nothing is booked, and
  (1.4) the fall is noted in `cloud.json` (`falls`: when, session, both figures; the last 50) and counted in
  `--status`. None had been seen by Dec 9, 2026.
  A session that went unread for weeks (past the first 50 rows, before 1.3) and is listed again is
  booked the same way: only what it added since, spread evenly over the gap, so a week takes its
  share of the gap and no more. When in that gap it was really spent, the list doesn't say.
- An entry is unique by session and read, and the store holds the last cost, so a relaunch never
  books anything twice.
- Remote Control sessions run on this Mac (tag `rc-child` or `remote-control-sdk`, an id a Claude Code
  process here bridged in `~/.claude/sessions/*.json`, or a folder in your home folder here) are the
  same work the transcripts already price: they go to a separate `rcChild` ledger that is shown nowhere
  (rc-child rows carry no cost today anyway).
- Signed out: the state says `signed_out`, nothing changes, and the next read tries again. A 429 waits
  15 minutes. A network error or an answer that won't parse keeps the store as it was. What a signed-out
  stretch missed is booked by the first read after it, the same way: a session first seen then, whole over its
  own life; one known before, its rise spread evenly over the gap. So nothing piles onto the day you sign in
  again and no cap is learned from the catch-up (Dec 9, 2026, after 16 days: $313.20 booked, $17.20 of it in that
  week).

Right-click → **Cloud sessions** turns it off (on by default); off, the numbers are as before
v0.9.26 and the in-memory token is dropped. (The Credits tab's usage-credits read is separate: it still reads the
same sign-in every 15 minutes.)

## API credits

The card starts from the balance you type in (`consoleCredits` in the app's defaults: left, when, optional
grant and expiry day). Anthropic has no endpoint for the prepaid balance, so that number is the anchor.

With a key in the keychain the meter reads the Admin API's cost report every 15 minutes (`CreditsFeed`):
cents as decimal strings in daily UTC buckets, about 5 minutes behind, summed over every page. Left = typed
balance − spend since. The typing day is a partial UTC bucket: the first read that same day stores what the
bucket already had (`baseline`) and only the rest counts; with no read that day (no key yet) counting starts
the next UTC day. The pace is the spend of the last 7 whole UTC days ÷ the days the report reaches back (its earliest bucket to today, at least 1, at most 7), so a key with three days of data isn't averaged over seven. The last read is in `consoleCreditsRead`.

Add the key yourself (paste it when asked; `-w` last keeps it out of the shell history):

```
security add-generic-password -U -s "Claude Meter Console key" -a console -w
```

The cost report takes an Admin API key, or a personal or service account key not scoped to a workspace;
workspace keys don't work, and the Admin API is unavailable for individual Console accounts (set the account
up as an organization first). 401 shows "turned down", 403/404 "can't read costs"; a failed read keeps the
last good numbers. `ClaudeMeter --credits-check` reads once and prints (saves nothing; on a refusal it also prints Anthropic's reason, e.g. `HTTP 403: Missing permissions` for an individual Console account);
`--extra-check` prints the usage-credits reads (amounts only). `--credits-check cost_report.json` runs a saved response through the same parsing and sums. `--status`
prints the balance and the last read.

## Notifications

At 80% and 95% of each window (as the card shows it, rounded), once per window, in one banner when a
jump crosses both, and when a 5-hour window that passed 80%
resets. The same two thresholds for the Fable limit, once per Fable week, from a real reading of it only (never an
estimate; nothing once its week has reset, or on a plan with no Fable limit): "Claude Fable limit at 80%". When the
pace puts the 5-hour cap 30 minutes out, once per window; with no 5-hour limit, the same for the weekly cap, once a
week ("Claude weekly cap in ~20m"). Also once when exact readings stop: Claude Code in use (a message in the last 15 minutes)
but no exact reading for an hour, when they normally come about once a minute. That usually means
a Claude Code update changed what the probe or statusline reads, or a sign-out; the alert quotes
the probe's last error (not while signed out: the sign-in alert says that). A new reading re-arms it. For Claude
Code's sign-in (1.4), once each: "Claude Code's sign-in ends soon" 3 days before the first day it can end, "…can
end any day now" on that day, and "Claude Code is signed out" when it has ended; a click on one opens the dropdown,
where the Sign in again button is. **Send test notification** (gear or right-click menu) checks they get through; if macOS
is blocking them it opens the Notifications settings pane.
