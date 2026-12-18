# Claude Meter: handoff

Updated 2026-12-17 by Claude (1.5 shipped). The finished story of each release, with every figure and every one of
Vinnie's words, is in `HANDOFF-HISTORY.md`, newest first; for 1.5 it is in `build/revamp/` (see below). This file is
only what is true now and what is left.

## 1.5 (shipped 2026-12-17)

**Status:** version 1.5 (build 105), "The revamp", shipped on Vinnie's "Implement all changes and recommendations
and ship it" (Dec 17, 10:39 PM Eastern). That sentence answered an ask spelled out as: commit the revamp, merge it to
`main`, tag `v1.5`, push, install and restart Claude Meter. So: one commit on `revamp-1.5` (this one), `main`
fast-forwarded to it, tag `v1.5` (a tag per release is this repo's standing practice), `main` and the tag pushed,
then `./scripts/build.sh --install` (a hidden relaunch). The local branch `revamp-1.5` stays, unpushed. The next
version is 1.6 (build 106).

**What is in it** (three passes, all Dec 17; line by line in `build/revamp/CHANGES-1.5.md`, the reports in
`build/revamp/REPORT.md`, `REPORT-2.md` and `REPORT-3.md`; `build/` is not in git, so those stay on this Mac):

- First pass, the revamp: the burn-rate dial on Burning now (his ask; its own Exception in CLAUDE.md); a dropdown
  and History look pass; matching menus and ⌘W; damaged saved files kept and never written over
  (`state.backup.json`); unknown flags exit 2; the Credits tab red again; prices re-checked.
- Second pass, on his "Go with all recommendations": dial look a kept and b, c and `--dial` removed; signed out, a
  weekly card with a day-old reading shows no reading; a failed probe's footer in plain words; Sync always takes a
  reading with no 5-hour limit; cloud spend in the 7-day pace tail and History's 5-hour peaks; clocks follow a
  12/24-hour or region change; the usage report answering clears a "not found" error.
- Third pass, the leftovers: signed out over a blank card the menu bar's % gets a "~" ("~40% · 3d0h"); the Fable
  card blanks by the weekly card's rule; the stalled-readings notification says a failed probe in the footer's
  plain words. History while signed out was left as it is (the recommendation).

**Checks on the shipped tree (Dec 17, 10:50 to 10:52 PM Eastern):** debug and release builds with no warnings; all
226 synthetic replay checks pass (6 of the 9 new ones fail with the third pass's fixes turned off); 81
renders, every dropdown 340 pt wide; `--window-check` fits; `./scripts/replay.sh`: PASS (weekly accuracy ±0.32 over 82 checks, growth 0.95×).

**After the install:** written to `build/revamp/REPORT-3.md` (the installed version, the caps before and after, the
first save). Before it, the installed 1.4 read: week 83%, caps 5h $691, week $2.0k (`capWeek` 1998.12).

**For Vinnie's own eyes** (nothing here could be checked without opening a window or changing his settings):

1. Both menus (the gear and the right-click): do their symbols show on macOS 27? If the gear's don't, build it from
   the same `NSMenu` as the right-click one (see Gotchas).
2. ⌘W: it closes History or Help when one is in front, else the dropdown.
3. The dial's needle while something burns here and in the cloud.
4. One press of Sync after 10 quiet minutes: it should take a reading now.
5. The tooltips (the footer's "Exact within a minute…", the cards', the Fable line's).
6. A live clock change: flip 12/24-hour in System Settings and the meter's times follow with no relaunch.

**Next steps:**

1. The list above.
2. The Monday replay check (9 AM) now runs on 1.5; compare its verdict with `build/revamp/REPORT-3.md`.

**Not built, by his choice (Dec 17):** red for 90%+ History windows; a visible "Exact within a minute…" footer line;
the renames in `build/revamp/STRINGS.md`.

**Seen and left (1.5):** signed out, the header's ring keeps the old %'s arc (the title beside it has the "~"), and
History still draws that week from the old reading (his call: leave); `--status` prints the probe's own text
("Claude Code CLI not found"), as does `state.json`.

**Gotchas (1.5):**

- A dev binary (`.build/debug/ClaudeMeter`) has its own, empty settings domain. Since 1.5 it reads the installed app's
  settings, read only, for `--status` and a live `--render`; anything else it does still runs on defaults ("Max").
- `CFFIXED_USER_HOME=<scratch dir>` points the data code at a scratch home, so a saved-file fix can be tried without
  touching the real `~/Library/Application Support/ClaudeMeter`. With `CLAUDE_CONFIG_DIR=<scratch>/.claude` and
  copies of the logs and the app's four data files in it, two builds can be replayed on exactly the same data
  (live data moves between two runs; `cp -cp` clones cost no disk).
- With no 5-hour limit Sync probes on the word of `fiveHourGoneSince` alone. If Anthropic gives the 5-hour limit
  back, a Sync pressed with no recent use before the next usage read notices (up to about 15 minutes) would open a
  window. Narrow, and accepted with item 6; say so if windows ever open on a Sync.
- The right-click menu asks macOS 27 to show its symbols (`preferredImageVisibility`, per item, in `App.swift`).
  The gear menu is a SwiftUI `Menu` and the SDK has no such switch for it; whether its symbols show can only be
  seen on screen. If they don't, build the gear menu from the same `NSMenu` as the right-click one.
- `scripts/render-all.sh` builds without the revamp's lock (`/tmp/claude-meter-revamp.lock`); don't run it while
  another build holds the lock.
- The stalled-readings alert's words are built in `Notifier.stalledBody` from `Probe.plain`; its key
  ("stalled|<last reading>|0") and the text saved as `probeError` are what other code matches, so reword only the
  plain sentences.
- To rebuild the version before this one: `git archive v1.4 | tar -x -C <scratch>` and `scripts/build.sh --install`
  there. 1.5 reads 1.4's files as they are and adds only `state.backup.json`.

## Current status

- **Version:** 1.5 (build 105), "The revamp". Shipped Dec 17 on Vinnie's "Implement all changes and recommendations
  and ship it" (10:39 PM Eastern). The next version is 1.6 (build 106).
- **Installed:** `~/Applications/ClaudeMeter.app`, by `./scripts/build.sh --install` right after this commit; the
  check after it is in `build/revamp/REPORT-3.md`. Before it the running copy was 1.4, up since Dec 15, 3:26 AM EST.
- **Branch:** `main`, tag `v1.5` and `origin/main` are the same commit (this one). The local branch `revamp-1.5`
  is left at it, unpushed.
- **Claude Code's sign-in:** by `--status` on Dec 17 it ends between Fri, Jan 8 and Mon, Jan 11, 2027 (by Jan 11 at
  2:50 AM Eastern at the latest). The meter first says so three days before the first of those days.

## What's done

Every release below is told in full in HANDOFF-HISTORY.md (same headings); 1.5 in `build/revamp/`.

- **1.5** (Dec 17): "The revamp". The burn-rate dial, the look pass, safer saved files, plain words for a failed
  probe, signed-out cards and title that don't pass an old number off as current.
- **1.4** (Dec 14): "Cloud use and the sign-in". The meter reads when Claude Code's sign-in ends and says so (gray
  ahead of time, red when signed out), with a Sign in again button; cloud sessions in Burning now; "cloud not read"
  wording; advisor calls counted; History's By model counts the cloud.
- **1.3** (Nov 19): "Personal burn". Every sessions listing read to its end, the project coordinators read; Today,
  the 7 day bars and the Fable line count the cloud.
- **1.2** (Nov 11): "Shared cap warning". The meter writes its cap warning into `state.json` for the usage band.
- **1.1** (Nov 10): the clean-up sweep, plus the batch Vinnie approved after it (weekly cap warning with no 5-hour
  limit, Fable alerts, grayscale finished, a row's own model).
- **1.0** (Nov 4): the review-fix batch (grayscale first, AM/PM run-out time, Ultra clean-up).
- **Ultra / no 5-hour limit** (v0.9.35, live since 2026-10-31 13:56Z) and everything older: HANDOFF-HISTORY.md.

## Next steps

1. **Vinnie's first real press of "Sign in again"** (before Jan 8, the first day the sign-in can end by `--status` on Dec 17). Nobody else may run `claude auth login`. If it
   says "Sign-in didn't finish", use Open Terminal, then fix `Probe.signIn`.
2. **Find the use neither the logs nor the sessions list shows.** Dec 14: about 6 of 9 weekly points between 8:20
   and 9:11 PM had no visible spend behind them. Cowork is the first suspect (17% of that week in "Share by app").
3. **The usage band** still has to read `capWarning` from `state.json` (its own repo; not started here).
4. **The weekly replay check** runs every Monday at 9 AM (scheduled task `claude-meter-weekly-replay`, still in
   `~/.claude/scheduled-tasks/` on Dec 17) and reports PASS or FAIL. Scheduled tasks run while the Claude app is
   open; a missed one runs at the next launch. Two one-off tasks are past and still on disk: `claude-meter-oct-15-check`
   and `claude-meter-dst-weekly-check` (Nov 4); removing them is his call.

## Not covered by the replay (open since 1.4)

- The first real press of Sign in again. By the hard rule nothing ran `claude auth login` here. What is proven is
  the state logic with a stand-in command; what is not: that the child process opens the browser from a menu bar
  app, that its exit code and stderr read as expected, and that the keychain record changes within the 10-minute
  watch. If the first press says "Sign-in didn't finish", Open Terminal is the fallback; then fix `Probe.signIn`.
- Open Terminal (it opens a Terminal window, so it was not run), and a click on a sign-in notification opening
  the dropdown (needs the installed app).
- Whether advisor spend counts toward the plan's weekly % like the turn's own. It is priced the same way, so I
  took it as counted. Whether a cloud session's `cost_usd` includes its own advisor calls or subagents: unknown.
- A real cost fall (none seen) and the real cloud-gap wording (needs the list to stop answering while signed in).
- Burning now for cloud rows is coarse: the list is read every 5 minutes and a rise is spread from the read
  before, so a row can show up to 5 minutes late and its $/hr is an average over that stretch.
- Never covered: `sync()` (the once-a-minute cadence, the retry backoff), the statusline tap, `Probe.swift` itself
  (after an install, confirm `ClaudeMeter --status` shows a fresh probe reading), and the live feeds' writes
  (`cloud.json`, `state.json`'s `capWarning`): a quiet meter never writes. README's "Replay test" has the full list.

## Open decisions (Vinnie's)

- Value this week (v0.9.23): option A is built; option B (the receipt) only means rewriting `WeekValueSection`'s body.
  Day columns are 8 (a 3 PM reset touches 8 dates), not the brief's 7; the alternative is 7 24-hour slices labelled by
  the weekday each starts on. Elsewhere was usually $0 because the weekly cap absorbed cloud use; v0.9.26 counts the
  cloud sessions exactly and in the cap, so "Other" is what's left (claude.ai chat, the phone, other computers) and
  can still be absorbed by the cap the same way.

- Mascots (v0.9.16): commit and push v0.9.16 (his typed words). Read "keep the model name text" in Burning now as keeping the model in the row's tooltip (moved there in v0.9.6 at Vinnie's request), not adding it back inline as the mockup shows; say if it should be inline. Help's section headers still wear the flame and snowflake, and its Burning now sample row has no mascot; left as is. Going cold names get about 70 pt now (was about 110) because of the mascot and family column.

- Fable (v0.9.14): it notifies at 80% and 95% since Nov 10 (item 11 above). Whether to also use the usage report's 5-hour and weekly numbers: it is a free reading that never opens a window, which the probe can't offer with no window open (the "Known limit" below), but it prints whole percents and the probe gives `unifiedWindows` fractions, so it was left out of calibration for now.

- From the 2026-10-11 audit, not done in v0.9.13:
  - Medium 1, Going cold never lists 5-minute-cache sessions: Help says so on purpose ("already cold by then"). Listing them means showing a session in Burning now and Going cold at once, or a shorter idle bar for that tier. Your call.
  - Cache tier from any 1h write (prior #9): kept as decided in v0.9.11.
  - Display and wording: a stale card still reading "exact"; Plan fit verdict wording, "Capped: never" and "Busiest 0%" when uncalibrated, "Exact readings logged since"; a one-day weekly average labelled an average; 99.6 printed "100%"; "~210% by reset" past the 150% pace line; the weekly project row's 0%; the open window bar past the plot edge; the ring dot angle.
  - Behaviour choices: Sync dropped while a probe runs; the probe-failure footer while tap readings flow; the stalled alert re-firing after 8 days, or right after wake; the weekly chart's shape before an early reset when little or nothing was logged here.
  - Plausible, not confirmed, left alone: a held window ended early with no later message; sign-out seen only on stderr, and any "login"/"expired" error text; the runaway title placeholder; per-model rows carried over; a title line after a cut-short line; the 7-day average with a reset after the last reading. nvm searches only the newest version (known).
- Audit leftovers: the 12 'skip' items in `claude-meter-open-findings-2026-10-11`, plus replay's drawn-vs-group window counting at the 7-day edge (#23, second half).
- From 1.4, unsure (not changed): Opus 4.8 in Pricing.swift has `fast: true` prices I couldn't confirm from the
  pricing page; the `utilization_precise` field in the usage read (finer than the whole-number %) is unused;
  "this week by app" said Cowork 26% that week and no listing shows Cowork sessions, so that part sits in Other.
- Suggested in 1.3 and 1.4, not built (his call): stacking the cloud on each day bar the way History's columns do;
  a "sign in again" reminder in the menu bar title itself on the last day. (1.3's other two suggestions, cloud rows
  in Burning now and By model with the cloud, were built in 1.4.)
- From the 1.1 sweep, seen and not changed: `ModelFamily.name` is unused (kept in case the model name goes back
  inline); `BarRow`'s `tint` has no caller passing one; `LogIndex.session(of:)` is only used to prune names;
  `--status` and the Credits card still say "over 7 days" / "this week" for a pace that may now cover fewer.

## Gotchas

- Cloud sessions (v0.9.26): the sessions list is an unofficial API (`anthropic-beta: ccr-byoc-2025-07-29`); if it
  changes or breaks, the feed goes quiet ("error" in `--status`), the ledger keeps what it had, and the numbers fall back
  to this Mac + Other as the days pass. Since 1.3 every listing is read to its end (`limit=100`, `after_id`), 30 pages
  at most; before, only the 50 newest rows were, and an older thread still in use was never read again. A session
  that does go unread and comes back is re-based from its stored cost (kept 60 days), not booked whole. If paging
  ever breaks (the cursor fields `has_more` / `last_id` renamed), each listing quietly reads its first 100 rows only:
  compare `--cloud-check`'s "listings:" line with the number of threads you know of. `cost_usd` is taken as priced
  like `Pricing.swift` (API list price); not checked. A Remote Control session on another Mac with the same folder path
  under the same home would be taken for this Mac's (not counted). `rcChild` is a reconciliation stub, counted nowhere.
- The keychain prompt (if any) names the binary that asks: the dev build in `.build/` and the installed app each may
  ask once. The token is never written; `cloud.json` holds titles, costs, times, models and folders only.

- Mascots: `--render` draws them still (motion is off outside the open dropdown), so a bob problem won't show in renders. To check it, temporarily flip `MascotsMoveKey.defaultValue` to true and render. Reduce Motion can only be checked on the real app.

- The Fable reading comes from `claude -p /usage`, parsed as text ("Current week (Fable): 9% used · resets Oct 14 at 2:59pm (America/New_York)"). A wording change in Claude Code would stop it quietly: the card would read "Waiting for a Fable reading." and `--status` "fable limit: not read yet" or an old reading. Check `Probe.usageLine` and `parseReset` first then. The report sometimes prints the Fable reset floored to the minute (2:59pm); the meter snaps it to the weekly window's reset when within 15 minutes.
- The usage report is a local command: `claude -p /usage` makes no model request (the result shows `total_cost_usd` 0, `num_turns` 0, `duration_api_ms` 0) and does not open a 5-hour window, so `refreshFable` is not behind the probe gate at all: it launches claude every 30 minutes while the app runs (every 5 with Fable in use here or no 5-hour window known to be open), about 3 seconds of CPU each time.

- Before calling anything done, run `./scripts/replay.sh` (must PASS). For view changes, also run `scripts/render-all.sh <dir>` and check light and dark. Replay doesn't exercise `Probe.swift`, so after an install confirm `ClaudeMeter --status` shows a fresh probe reading.
- `scripts/build.sh --install` kills and relaunches the menu bar app. A plain `build.sh` only writes `build/`.
- Releases bump `Resources/Info.plist` (version and build) and use `vX.Y: …` commit messages (`vX.Y.Z` before 1.0).
- Vinnie's Mac needs his own typed go-ahead for each commit and push.
- Known limit (narrowed in v0.9.15): with no 5-hour window open by this Mac's reckoning AND the usage report listing none, the meter can't probe, because a probe would open a window. A window opened elsewhere is now found by the report within about 5 minutes (sooner on Sync, which reads the report and probes once it answers).
- v0.9.15 trusts `claude -p /usage` not to open a window: the probe gate now opens on its session line. A wording change fails safe (an unread reset is nil, and nil means no window; since v0.9.25 a session reset over 5 h out is dropped too). But the "no window opened" claim rests on the report showing `total_cost_usd` 0 and `duration_api_ms` 0, not on a test run with no window open. If a future Claude Code made `/usage` a model request, it would itself open windows; check that first if windows start opening with no use.
- Cost of v0.9.15: the usage report launches every 5 minutes whenever no window is known open (most of an idle night), about 3 seconds of CPU each. Not in Ultra mode since the next batch: every 30 minutes there.
- Use off this Mac (cloud sessions, claude.ai) shrinks the calibrated cap, because each reading divides local spend by a % that includes the other use. On Oct 10 it fell from about $198 to $76. The live % stays exact (a reading every minute). Burning now's %/hr and the estimate between readings run high on cloud days.
- Tried and rejected: skipping calibrations that imply a much smaller cap (to ignore cloud use). Estimates and the pace then grew only 0.5x as fast as the readings on cloud days, so "capped at" and the cap warning would come late. Replay's growth check fails.
- Tried and rejected: a 5-minute hold on the probe gate after a reset. It fails replay by blocking probes after real window openings.
- The 5-hour % weights turns by API list price (`Pricing.swift`). A new model id falls back to the newest price in its family. Update the table when models change, from the live pricing page (https://platform.claude.com/docs/en/about-claude/pricing): Fable 5.2 went a week on Fable 5.1's price, and Sonnet 5.5's cache reads were set wrong on Nov 4.
- Desktop thread titles come from `~/Library/Application Support/Claude/claude-code-sessions/*/local_*.json`, an undocumented format. If it changes, rows quietly fall back to folder names.
- The app's placeholder titles ("Remote Control session (from a project)", "Local session (from a project)") are matched by prefix or suffix (`DesktopTitles.isPlaceholder`). If the app changes that wording, the placeholder shows again; check one record's `title` first.
- Keep the folder at `~/Code/Claude Meter`. Scheduled checks and Claude Code history depend on that path.
