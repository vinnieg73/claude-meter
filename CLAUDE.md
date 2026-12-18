# Claude Meter

Menu bar meter for Claude plan limits. See README.md for how it works.

## Scope

The tool is feature-complete. Work here is bug elimination only: no new features, no
redesigns, no new settings. A fix may touch any code it needs to, but should not change what
the meter shows or does beyond correcting the bug.

Exception (2026-10-06, asked for by the user): a one-time visual pass, done in v0.9.0. Scope is back
to bug elimination.

Exception (2026-10-08, asked for by the user): a Help window (right-click → Help…, or the gear menu)
that explains everything the meter shows in plain words, done in v0.9.4. Scope is back to bug
elimination. When a fix touches a view, check it with `scripts/render-all.sh <dir>` (every
state, light and dark, from `Fixtures.swift`).

Exception (2026-10-09, asked for by the user): Burning now and Going cold name sessions by the
desktop app's thread title, and tag rows that share a name with when each last ran, done in v0.9.5;
in v0.9.6 (also asked for) the model moved to the row's tooltip so names fit. Scope is back to bug
elimination.

Exception (2026-10-11, asked for by the user): a new app icon, "Night Shift" (design in
design/icon-night-shift/), drawn by scripts/make-icon.swift, done in v0.9.11. Scope is back to bug
elimination.

Exception (2026-10-10, asked for by the user): one notification when exact readings stop (an hour of
Claude Code use with none), done in v0.9.8. Scope is back to bug elimination.

Exception (2026-10-11, asked for by the user): a Fable card showing the separate weekly Fable limit
(read from `claude -p /usage`) and this Mac's Fable share of the overall windows, pink, with a Help
section, done in v0.9.14. Scope is back to bug elimination.

Exception (2026-10-12, asked for by the user): Claude Code mascots in the dropdown ("Option C" from
a mockup the user approved), drawn in `Mascot.swift`: a running crew in the header, still mascots on the
limit cards, running ones in Burning now and eyes-shut ones in Going cold, coloured by model family,
moving only while the dropdown is open. The menu bar is unchanged. Done in v0.9.16; v0.9.17 (also asked for) made
Going cold two-line rows and put Burning now tags under the name so names read. Scope is back to
bug elimination.

Exception (2026-10-26, asked for by the user): same-named rows in Burning now and Going cold are tagged with when
each session started ("Started 1:05 PM"; "· started 12:21 PM" on a cold row), not when it last ran, so a burning and a
cold "Pocket Fishing" read as two sessions. Last ran stays as the fallback. Done in v0.9.29. Scope is back to bug
elimination.

Exception (2026-10-17, asked for by the user): Remote Control sessions the desktop app left on its
placeholder title are named by the app's summary of their last turn, else their project, done in
v0.9.19. Scope is back to bug elimination.

Exception (2026-10-19, asked for by the user): "Value this week" in History (option A of the mockup
https://claude.ai/artifact/HDDp8xFFM5aW9RoCLEy7s7): the week so far at pay-as-you-go prices against the
plan's weekly price (Plan in History.swift holds the prices), by day and model, and one line under the
weekly card that opens History, done in v0.9.23. Scope is back to bug elimination.

Exception (2026-10-25, asked for by the user): one cloud feed shared by Meter, Dashboard and Swarm Watch. The meter
reads Anthropic's sessions list (Swarm Watch's reader, GET only, the Claude Code sign-in held in memory) every 5 minutes
and books each cloud session's exact `cost_usd` into `cloud.json` (`CloudFeed.swift`). Value this week becomes this Mac +
Cloud sessions (exact) + Other (the estimate, was "Elsewhere"), "This week" lists cloud sessions by title, and cloud spend
counts in calibration, the estimate between readings and the pace, so cloud use no longer shrinks the cap. A right-click
setting "Cloud sessions" (on), `--cloud-check`, and cloud lines in `--status`. Done in v0.9.26. Scope is back to bug
elimination.

Exception (2026-10-27, asked for by the user): an API credits card for the Console's prepaid credits (mockup
https://claude.ai/artifact/2G5n3LjuH6XWtyBfmZhVBt). The balance is typed in (gear or right-click → API credits…); a
Console key in the keychain adds real spend from the Admin API's cost report (`Credits.swift`). `--credits-check`, lines
in `--status`, fixtures `credits`, `creditslow`, `creditstyped`, `creditsexpired`. Also asked for: a Usage credits card
for claude.ai extra usage (monthly spend vs limit, prepaid balance), read with the Claude Code sign-in from
`/api/oauth/usage` and `.../prepaid/credits` (`PlanCredits`, `--extra-check`). With both cards the dropdown could outgrow
the screen, so the live dropdown's modules now scroll past the screen's height (`capToScreen`; renders draw it whole).
Done in v0.9.30. Scope is back to bug elimination.

Exception (2026-10-28, asked for by the user: "move everything that has to do with API credits to its own tab"): the
dropdown has two tabs under the header, Usage and Credits (`DropdownTabs`, `dropdownTab` default); both credit cards
moved to Credits, with a Set up note when no balance is typed and a red dot on the Credits tab while a card there is red
(`CreditsView.alarm`, `limitReached`). Fixtures `creditsalert`, `nocredits`; the credits fixtures render the Credits tab.
Done in v0.9.32. Scope is back to bug elimination.
Same release (asked for: "can we fix them first"): the replay fed no cloud spend, so it failed 4 checks on a meter
that was fine; it now replays cloud.json's ledger and checks the probe gate after resets opened away from this Mac.
v0.9.33 (asked for: the red dot "reads like a notification"; then "go ahead with your recs"): no dot. The tabs say their
headline in words ("Usage · 62%", "Credits · $107 left", red "Credits · out Nov 11"), and while extra usage is off the
5-hour and weekly cards say so from 70% (`ExtraOffLine`).

Exception (2026-10-29, asked for by the user: Claude Duet usage, "a completely inclusive and holistic overview", "as long
as it doesnt make things too crowded"): one gray line under the weekly card, "Share by app: Code 86% · Chat 8% · Cowork 4% ·
Duet 2%", from `seven_day_breakdown` in the usage read (`PlanCredits.Surface`, `weekSurfaces`), repeated under Value this
week in History and in `--status`. Done in v0.9.34. Scope is back to bug elimination.

Exception (2026-10-30, asked for by the user: "familiarized with the new changes to the claude plans", then approved the
mockups "that looks good"): Max 20x became Ultra (10x Pro weekly, no 5-hour limit once Anthropic verifies the account).
Plans read Pro, Max, Ultra (raw values unchanged), Plan fit uses per-window multipliers, and the meter switches itself to
week-only (no 5-hour card, alerts or History windows; menu bar "41% · 3d4h"; burn %/hr of the week; probes gated on recent
use) once two usage reports list no `session` limit, back on the first that lists one (`fiveHourGoneSince`, fixture
`ultra`, a synthetic replay case, a "5-hour limit:" line in `--status`). Built ahead of his account being verified, so
the real switch is untested on live data. Scope is back to bug elimination.

Exception (2026-11-04, asked for by the user: "i want all the fixes implemented", from the Fable review of 0.9.35, and "AM or
PM" on the menu bar run-out time): grayscale first (colour only from 90% and for real alerts; mascots keep theirs), no
5-hour windows or Plan fit rows in History with no 5-hour limit, a fresh week holds today's pace for a day, weekly caps for
runaways and Going cold in Ultra mode, folder names for "Local session" rows, matching menus, a slower Fable report in
Ultra mode, Sonnet 5.5 cache reads at $0.20, and the AM/PM title. Scope is back to bug elimination.

Exception (2026-11-10, asked for by the user: "find everything that's broken, inconsistent, inefficient, or no longer
needed. Fix what you're sure about and list the rest"): a clean-up sweep. Prices for Fable 5.2 and Sonnet 5.5 cache reads
($0.10), dead code removed, comments brought in line with the grayscale look. The list is in HANDOFF.md. Scope is back
to bug elimination.

Exception (2026-11-10, asked for by the user: "go ahead and make all recommended changes please", for the list the sweep
left him, then "the dots that show what model is running need to be accurate"): a weekly cap warning when there is no
5-hour limit (`pace-week`), Fable limit alerts at 80% and 95% (`fable`), the grayscale pass finished (the cold chip,
Help, links, the footer's lines), the API credits pace over the days the report reaches back, and a row's mascot and
model from the session's own loop, not a subagent's (`Turn.sidechain`). The list is in HANDOFF.md. Scope is back to bug
elimination.

Exception (2026-11-11, asked for by the user: "send all recommendations and fixes to the appropriate thread and have
them all implemented", for the usage band's cap warning disagreeing with the meter's): the meter writes its own cap
warning into `state.json` (`capWarning`: window, capAt, resetsAt, at; `Meter.shareWarning`) so the band can show the
menu bar's instead of its own simpler math, with a "shared cap warning:" line in `--status`. Nothing the meter shows
changes. The shape is in README.md ("Reading the meter from another tool"). Scope is back to bug elimination.

Exception (2026-11-19, asked for by the user: "doesnt look like its tracking my specific burn anymore"): the cloud
feed reads every listing to its end (`limit=100`, `after_id`, 30 pages at most) and a fourth one, the project
coordinators (`tags=hearth-overview`); and Today (total, "Cloud: …" rows, models), the 7 day bars and the Fable card's
line ("This Mac + cloud: …") count the cloud sessions with this Mac. `--cloud-check` says what a read would book on
top of `cloud.json`; fixture `cloudtoday`. Done in 1.3. Scope is back to bug elimination.

Exception (2026-12-09, asked for by the user: "I mainly work in projects now which sometimes are only in the cloud or
majority of it is in the cloud. my claude meter is not reading my usage correctly, please fix that"; told that
Anthropic ends each Claude Code sign-in after about a month and that the meter can't keep one alive: "im cool with
skipping it if you add a button into the drop down tool and into the tool itself that i can just click and it runs
that command to keep authorizing the claude meter"): the meter reads when Claude Code's sign-in ends (the keychain
record's dates only) and says so in words on top of the Usage tab and History, ahead of time (gray) and when signed
out (red, the only red), with one notification each; a "Sign in again" button there, in both menus and in Help runs
`claude auth login` as a child process (`SignIn.swift`, `Probe.signIn`; 5 minutes, Cancel, an Open Terminal
fallback) and everything is read again after it. Also: cloud sessions as Burning now rows ("Cloud session"), History's
By model with cloud, "cloud not read" wording when the list stops answering, advisor calls counted
(`LogIndex.parseTurns`), cost falls noted, a "sign-in:" line in `--status`, `--cloud-check --detail`. Fixtures
`signinsoon`, `signinanyday`, `signinwaiting`, `signinfailed`, `signindone`, `cloudburn`, `cloudgap`, History
`signedout`. The meter must never read out, store, refresh or mint the sign-in token, and never be built to get
around the month (no one-year token): both were ruled out that day. Done in 1.4. Scope is back to bug elimination.

Exception (2026-12-17, asked for by the user: "spin up a thread for each tool and do a /anthropic-skills:fable-revamp
for it"; the revamp's brief: "Revamp, polish and improve the whole tool while keeping its core feel and purpose"): a
look and safety pass. Thin share bars under row text, a label column on the pace and budget lines, "Today  This week"
as two words, the footer's fixed line moved to a tooltip; History with one summary line per section, Plan fit in
words and a four-line footnote; matching menus and ⌘W; damaged saved files kept, never written over, with
`state.backup.json` to fall back on; unknown flags exit 2; the Credits tab red again; Help, README and HANDOFF
rewritten for what the meter does now. Done in 1.5. Scope is back to bug elimination.

Exception (2026-12-17, asked for by the user: "are you able to add a meter/dial thing like the vitals dials to the
claude meter drop down menu that shows your current burn rate of tokens?"): a burn-rate dial drawn like the Vitals
dials (`BurnDial.swift`, `Meter.burnRate`), look a, in the header of the Burning now card, which is now always there.
The needle is the last 15 minutes in dollars an hour, this Mac and cloud sessions together, because cloud sessions
have no token counts (dollars only); tokens a minute are shown and named as this Mac's. A full dial is the busiest
quarter-hour of the last 7 days (never under $20/hr). Two other looks (b, c) and a render-only `--dial` switch were
drawn for him to choose from and taken out once he kept a. A synthetic
replay check covers its rate, its busiest quarter-hour, the cloud burning alone and the cloud not read. Done in 1.5.
Scope is back to bug elimination.

Exception (2026-12-17, asked for by the user: "Go with all recommendations", for the list the 1.5 revamp left him):
signed out, a weekly card whose reading is a day old shows no reading; a failed probe's footer line in plain words
with what to do (`Probe.plain`, display only: the text in `state.json` and matched in code stays); with no 5-hour
limit Sync always takes a reading (`Meter.mayProbe`; the meter's own probes stay gated); cloud spend in the 7-day
pace's tail and History's 5-hour peaks; clock formatters remade when the 12/24-hour or region setting changes.
He said no to red History windows, a visible "Exact within a minute" footer line and renames. Done in 1.5. Scope
is back to bug elimination.

Exception (2026-12-17, asked for by the user: "Implement all changes and recommendations and ship it", for the four
leftovers of that second pass): signed out over a blank card, the menu bar's % gets a "~" ("~40% · 3d0h"; nothing
else in the title changed); the Fable card blanks by the weekly card's rule (signed out, its reading over a day
old); the stalled-readings notification says a failed probe in the footer's plain words (`Notifier.stalledBody`;
the saved text and the alert's key stay). History while signed out was left as it is. Done in 1.5. Scope is back
to bug elimination.

Before calling a fix done, run `./scripts/replay.sh` and confirm PASS. It replays the real history
log and transcripts through the working tree (read-only) and checks window openings, the probe
gate, duplicate alerts and accuracy. If a fix guards something the replay doesn't cover, say so.

Note (2026-10-19, asked for by the user): the status item fits its text (variable length), as before v0.9.20. A fixed
slot (v0.9.20–21) left blank space that Vinnie disliked; v0.9.22 went back. Kept: autosaveName, skipping redraws that
change nothing, tabular digits (the width only changes when the number of characters does).

Note (2026-10-19, asked for by the user, v0.9.24): to fit beside the 58 pt Vitals dials (178.5 pt right of the notch),
a title with the weekly % drops the 5-hour % (the ring shows it): "2h50m wk 41%", at most "cap 10:49 wk ~100%"
(169 pt).

Note (2026-11-04, asked for by the user): the run-out time in the title says AM or PM (`Fmt.periodClock`). This replaces the
2026-10-19 rule of no AM/PM. The text budget beside the notch is 140 pt (`Fmt.titleTextBudget`); `Fmt.fittingTitle` drops the
word "cap" when the title would be wider ("~99% · cap Wed 10:49 AM" is 163 pt, "~99% · Wed 10:49 AM" 138 pt).

## Lessons

- Anything that widens a Going cold or Burning now row can push the whole dropdown past 340 pt (it shifts and clips at both edges): check the `long` fixture, which carries the longest tags and amounts (v0.9.16).
- Since v0.9.5 any desktop app title beat the project, so its placeholder "Remote Control session (from a project)" named most Remote Control rows; a title source can hold placeholders, not just names (v0.9.19).
- A `variableLength` status item whose title changes width re-lays out the whole menu bar, so icons slide in and out from behind the notch. Keep one fixed `length`; a fixed-length button centres its content, so pad the image to pin it (v0.9.20).
- `Fmt.clock` writes "10:49 PM" with a narrow no-break space (U+202F); a typed "10:49 PM" is 2 pt wider. Measure with the real formatter (v0.9.20). (v0.9.24: the title used `Fmt.bareClock`, no period; Nov 4: it says AM/PM again via `Fmt.periodClock`, and bareClock is gone.)
- Only the probe measures at its reading's time. A tap.json drop-in from another tool (Claude Dashboard, Oct 12) carried an old weekly 50% while the week was at 59%; taken as measured it faked an early reset and taught a weekly cap of $150. Drop-ins now count like the statusline (v0.9.18).
- A window sized to its content (`sizingOptions = .preferredContentSize`, not resizable) runs under the Dock once the content outgrows the screen: History did at 1025 pt on a 874 pt visible screen after "Value this week" went on top. Windows open at min(content, visibleFrame − margin), scroll, resize in height, and clamp a saved size; check with `ClaudeMeter --window-check` (v0.9.23).
- A replay starts from a blank state, so it learns caps the way a fresh install does: a first weekly cap taken at 5% (Oct 23: $142 from $7, the real cap ~$209) lingered because the blend only nudges a held cap at low %, and failed "This week" shares and weekly growth. The first weekly cap now waits for 10%. The live app never showed it (its cap carries over), so a replay FAIL can be a real cold-start bug, not aging data (v0.9.27).
- A signed-out CLI (Oct 24–26) leaves days with no probe readings, so the replay's real-data floors (openings, gate points, 5-hour growth) fail on any code; compare with a stash run on `main` before blaming a change (v0.9.28).
- The replay fed no cloud spend while the live meter counts it, so once most use moved to cloud sessions (Oct 25 on,
  ~$500–1000/day vs ~$25 on this Mac) it learned the caps from this Mac alone and failed accuracy, growth and the
  "This week" shares on a working meter. A test harness has to feed every input the live code reads (v0.9.32).
- Oct 29: one cloud session rose $77.65 in 4 minutes ("Research regional fishing limits") and Anthropic's 5-hour and weekly %
  never moved for it, so the "This week" shares ran 3 pts over the weekly card for a minute. The replay now fails only
  breaches lasting 5 minutes; if such rises repeat, find which sessions aren't charged to the plan (v0.9.34). Its
  History window count now starts at the later of the 7-day horizon and the replay's first reading.
- The weekly cap was the week's average spend per point, which lags when a point costs more as the week goes on (Oct 28–30: $2.2–2.7k against ~$3k from the climb, estimates 1.14× the readings, mostly Opus cloud sessions). It is now the larger of the average and the last day's climb; the larger, because the day's climb alone read low around an uncharged cloud rise and failed the "This week" shares (v0.9.35).
- With the 5-hour limit gone, the replay's 5-hour floors (openings, gate points) still counted the old 5-hour readings as a 3-day span and demanded the full floors, so it FAILed on a working meter; once the switch is seen they are waived (Nov 4).
- Anything in a view that reads `cap5h` or `fiveHour` goes stale after the Ultra switch (runaways, Going cold prices, "calibrated", History windows, Plan fit rows): grep for both when touching Ultra behaviour (Nov 4).
- A pace projected from one busy sitting in a week's first hours reads as a cap ("out Tue 5:30 AM" at 5% after 4 hours). Hold projections until the week is a day old (Nov 4).
- The statusline tap isn't broken when it is quiet: only terminal Claude Code sessions run a statusline, never the desktop app. Check `claude-meter-tap` with a piped sample before blaming it (Nov 4).
- NSStatusItem Preferred Position values on macOS 27 are not screen coordinates and can't be seeded reliably; only autosaveName plus a user ⌘-drag (v0.9.21).
- Prices come from the live pricing page, not from memory or a cached copy: Fable 5.2 had no row for a week and ran at Fable 5.1's price, and Sonnet 5.5's cache reads were set to $0.20 when the page says $0.10 (Nov 10).
- A replay FAIL "early resets: the readings show 0, the meter recorded 1" right at the start of the span was a reset from before the span carried in on its first reading (its `restartedAt`), not a meter bug; the replay now counts a restart only against a window the meter already held (Nov 10).
- "Not tracking my burn" (Nov 19) was two things. The numbers Vinnie looks at (Today, the day bars, the Fable line) counted this Mac alone while nearly all his use had moved to project threads ($3.10 here beside $52 in the cloud that day): when where the work happens moves, check which numbers still only count the old place. And the cloud feed read 50 rows of a list ordered newest-created first, with coordinators in a listing it never asked for: a list read with a `limit` and no paging silently loses its oldest rows once it outgrows the limit, so page it, and check a row's parent ids against what the listings return.
- "Not reading my usage correctly" (Dec 9) was a sign-out nobody was told about: Claude Code's sign-in ended Nov 24 at Anthropic's month limit, so the probe, the usage report and the cloud list all stopped at once and for 16 days the dropdown showed this Mac's dollars ($6.30 that day) as if they were everything, with one small "Probe failed" line. When every exact source hangs off one thing (the sign-in), losing it has to be the loudest thing the meter says, and every number has to say what it no longer counts. The end date was readable all along (`refreshTokenExpiresAt` in the keychain record). The feed itself was fine: 1.3's catch-up after 16 days booked $313.20 spread over the gap, nothing piled on the day, no cap moved.
- A transcript line's `usage` totals leave out `iterations[]` entries of `type: "advisor_message"` (a second model consulted mid-turn, with its own `model`): $537 over two months was never counted. When a log format grows a nested list, check whether the totals beside it include it (Dec 9).
- Never test the Sign in again button with the real command: `claude auth login` opens the browser and replaces the live sign-in. `SignInRunner.launch` is nil everywhere but the running app (`Meter.start`); the replay and renders use a stand-in or none (Dec 9).
- The replay's weekly floor counted days of span between readings; after a long sign-out a handful of drop-in readings span days and can be checked three times, so it FAILed on 1.3 and 1.4 alike ("only 3 weekly accuracy checks, need 21"). A floor has to follow what could be checked, not the calendar (Dec 9).
- A replay FAIL "weekly estimates grew 0.60× what the readings measured (a wrong cap)" on Dec 14 was no wrong cap: from 8:30 to 9:00 PM the week rose 7 points beside $2 of spend this Mac and the sessions list could see (the week ran $10 to $23 a point; 10 points that hour for $50). Lay the week out in 3-hour steps (points against visible dollars) before touching the cap: one outlier step is use the meter can't see (Cowork was 17% of that week), and the replay now sets such checks aside and says so. 1.3 failed the same way.
- "Wrong model colours" (Nov 10: orange Sonnet mascots on threads Vinnie knew as Fable) was the meter being right: a cloud thread on Fable starts a Remote Control session on this Mac with no model, and it takes the Mac's default (Sonnet 5.5). Check `requestedModel` and `message.model` in the session's transcript before blaming the row; `~/.claude/sessions/*.json` records no model.
- A share drawn as a block behind a row's text reads as a glitch at small values (1.4's Burning now, Today and This week); draw it as a thin bar under the words (Dec 17).
- A failed read must never be followed by a write of what little was read: 1.4 could prune `history.jsonl` to nothing after a read that failed, and wrote an empty ledger over an unreadable `cloud.json`. Set the file aside and keep it (Dec 17).
- A dev build (`.build/debug/ClaudeMeter`) reads its own, empty settings domain, so its live renders and `--status` showed "Max" on an Ultra account; check which defaults domain a binary reads before trusting what it says about settings (Dec 17).
- A flag set and never read survives when the docs say what the code should do rather than what it does: the Credits tab's red (`CreditsView.alarm`) was set from v0.9.33 and never drawn, while README and Help said red. Write docs from the code and a render (Dec 17).
- Words that tell him to press a button have to be true on every plan: 1.5's "Install it, then press Sync." did nothing with a 5-hour limit and no window open, where Sync runs only the usage report and that cleared a sign-out error alone. When a line names a control, walk what the control does in each mode (Dec 17).
- A replay FAIL "signed out by the keychain's word, the weekly card still shows a guess" on the 1.5 tree was the test, not the meter: that synthetic case only made an estimate through cloud spend the cases before it had left in the meter, and a new case added after them (the dial's) left none. A synthetic case sets up everything it depends on itself; when one starts failing after another was added or moved, look at what the earlier one leaves behind (Dec 17).
- When one card stops showing a reading for a reason (1.5: signed out, the weekly card after a day), every other place that shows the same kind of number has to follow the same rule in the same change: the menu bar title went on saying "40%" as if exact and the Fable card "3%, exact · 2d ago" beside a card that said there was no reading. Grep for every reader of the value before calling a display rule done (Dec 17).
